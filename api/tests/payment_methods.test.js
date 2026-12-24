const { api, pool, bearer, registerDriver, loginOfficer, addVehicle, bookableDate, cleanup } = require('./helpers');
const { CODES, METHODS } = require('../src/config/paymentMethods');

let driver, officer, car, zone;
const book = (body) =>
  api().post('/sessions').set(bearer(driver.token)).send({
    vehicle_id: car.id,
    zone_id: zone.id,
    duration_minutes: 30,
    start_at: '09:00',
    ...body
  });

beforeAll(async () => {
  driver = await registerDriver();
  officer = await loginOfficer();
  car = await addVehicle(driver);
  [[zone]] = await pool.query('SELECT id FROM parking_zones ORDER BY id LIMIT 1');
});

afterAll(async () => {
  await cleanup();
  await pool.end();
});

describe('the list of methods', () => {
  test('has e-wallets, FPX banks and a card option, each with a unique code', () => {
    expect(new Set(CODES).size).toBe(CODES.length);
    const groups = new Set(METHODS.map((m) => m.group));
    expect([...groups].sort()).toEqual(['card', 'ewallet', 'fpx']);
    expect(CODES).toEqual(expect.arrayContaining(['tng', 'grabpay', 'boost', 'shopeepay', 'card', 'fpx_maybank2u']));
    for (const m of METHODS) expect(m.label.length).toBeGreaterThan(2);
  });
});

describe('paying for parking with a method', () => {
  test('the method and a reference number come back and are saved', async () => {
    const res = await book({ date: bookableDate(1), payment_method: 'tng' });
    expect(res.status).toBe(201);
    expect(res.body.payment).toMatchObject({ method: 'tng', method_label: "Touch 'n Go eWallet" });
    expect(res.body.payment.reference).toMatch(/^PA-\d{8}-\d{6}$/);

    const list = await api().get('/payments').set(bearer(driver.token));
    const row = list.body.payments.find((p) => p.reference === res.body.payment.reference);
    expect(row).toMatchObject({ type: 'SESSION', method: 'tng' });
  });

  test('every listed method is accepted', async () => {
    // one vehicle per method, so the bookings do not overlap
    for (const code of CODES) {
      const v = await addVehicle(driver);
      const res = await api()
        .post('/sessions')
        .set(bearer(driver.token))
        .send({ vehicle_id: v.id, zone_id: zone.id, duration_minutes: 30, date: bookableDate(2), start_at: '10:00', payment_method: code });
      expect([code, res.status]).toEqual([code, 201]);
      expect(res.body.payment.method).toBe(code);
    }
  });

  test('references are unique', async () => {
    const [rows] = await pool.query(
      'SELECT COUNT(*) c, COUNT(DISTINCT reference) d FROM payments WHERE user_id = ? AND reference IS NOT NULL',
      [driver.id]
    );
    expect(rows[0].c).toBeGreaterThan(1);
    expect(rows[0].d).toBe(rows[0].c);
  });

  test.each([['bitcoin'], ['TNG'], [''], ['fpx_'], [123], [null]])('an unknown method %j is a 400 and nothing is saved', async (method) => {
    const before = (await pool.query('SELECT COUNT(*) c FROM payments WHERE user_id = ?', [driver.id]))[0][0].c;
    const res = await book({ date: bookableDate(3), payment_method: method });
    expect(res.status).toBe(400);
    const after = (await pool.query('SELECT COUNT(*) c FROM payments WHERE user_id = ?', [driver.id]))[0][0].c;
    expect(after).toBe(before);
  });

  test('without a method it still works and the method is simply empty (older app versions)', async () => {
    const v = await addVehicle(driver);
    const res = await api()
      .post('/sessions')
      .set(bearer(driver.token))
      .send({ vehicle_id: v.id, zone_id: zone.id, duration_minutes: 30, date: bookableDate(4), start_at: '11:00' });
    expect(res.status).toBe(201);
    expect(res.body.payment.method).toBeNull();
    expect(res.body.payment.reference).toMatch(/^PA-/);
  });

  test('a failed payment saves no session, no payment and uses up no reference', async () => {
    const v = await addVehicle(driver);
    const count = async (t, col, val) => (await pool.query(`SELECT COUNT(*) c FROM ${t} WHERE ${col} = ?`, [val]))[0][0].c;
    const sessionsBefore = await count('parking_sessions', 'vehicle_id', v.id);
    const paymentsBefore = await count('payments', 'user_id', driver.id);
    const res = await api()
      .post('/sessions')
      .set(bearer(driver.token))
      .send({ vehicle_id: v.id, zone_id: zone.id, duration_minutes: 30, date: bookableDate(5), start_at: '12:00', payment_method: 'grabpay', simulate_failure: true });
    expect(res.status).toBe(402);
    expect(await count('parking_sessions', 'vehicle_id', v.id)).toBe(sessionsBefore);
    expect(await count('payments', 'user_id', driver.id)).toBe(paymentsBefore);
  });

  test('the officer can see how a payment was made', async () => {
    const res = await api().get('/enforcement/payments').query({ plate: car.plate_number }).set(bearer(officer));
    expect(res.status).toBe(200);
    const row = res.body.payments.find((p) => p.method === 'tng');
    expect(row).toBeDefined();
    expect(row.reference).toMatch(/^PA-/);
  });
});

describe('paying a summons with a method', () => {
  let summonsId;
  beforeAll(async () => {
    const issue = await api()
      .post('/summons')
      .set(bearer(officer))
      .send({ plate_number: car.plate_number, zone_id: zone.id, offence_code: 'PROHIBITED_AREA' });
    summonsId = issue.body.summons.id;
  });

  const pay = (body) => api().post(`/summons/${summonsId}/pay`).set(bearer(driver.token)).send(body);

  test('an unknown method is a 400 and the summons stays unpaid', async () => {
    expect((await pay({ payment_method: 'cheque' })).status).toBe(400);
    const mine = await api().get('/summons/mine').set(bearer(driver.token));
    expect(mine.body.summons.find((s) => s.id === summonsId).status).toBe('UNPAID');
  });

  test('a failed payment leaves it unpaid', async () => {
    expect((await pay({ payment_method: 'boost', simulate_failure: true })).status).toBe(402);
  });

  test('a good payment returns the method and reference, and shows in History', async () => {
    const res = await pay({ payment_method: 'fpx_cimb' });
    expect(res.status).toBe(200);
    expect(res.body.payment).toMatchObject({ method: 'fpx_cimb', method_label: 'CIMB Clicks' });
    expect(res.body.payment.reference).toMatch(/^PA-\d{8}-\d{6}$/);

    const list = await api().get('/payments').set(bearer(driver.token));
    const row = list.body.payments.find((p) => p.reference === res.body.payment.reference);
    expect(row).toMatchObject({ type: 'SUMMONS', method: 'fpx_cimb' });
  });

  test('paying again is still refused', async () => {
    expect((await pay({ payment_method: 'tng' })).status).toBe(409);
  });
});
