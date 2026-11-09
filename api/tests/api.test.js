const jwt = require('jsonwebtoken');
const {
  api, pool, bearer, rand, registerDriver, loginOfficer, addVehicle, bookableDate, nextSunday, cleanup, created
} = require('./helpers');

let alice, bob, officer, aliceCar, zone;

beforeAll(async () => {
  alice = await registerDriver();
  bob = await registerDriver();
  officer = await loginOfficer();
  aliceCar = await addVehicle(alice);
  const res = await api().get('/zones').set(bearer(alice.token));
  zone = res.body.zones[0];
});

afterAll(async () => {
  await cleanup();
  await pool.end();
});

describe('auth', () => {
  test('register returns a token and never the password hash', async () => {
    expect(alice.token).toBeTruthy();
    const me = await api().get('/auth/me').set(bearer(alice.token));
    expect(me.status).toBe(200);
    expect(me.body.user).toMatchObject({ email: alice.email, role: 'driver' });
    expect(JSON.stringify(me.body)).not.toMatch(/password/i);
  });

  test('duplicate email is rejected (409)', async () => {
    const res = await api().post('/auth/register').send({ name: 'Dup', email: alice.email.toUpperCase(), password: 'Passw0rd!x' });
    expect(res.status).toBe(409);
  });

  test.each([
    [{ name: 'A', email: 'a@b.co', password: 'Passw0rd!x' }, 'short name'],
    [{ name: 'Valid', email: 'not-an-email', password: 'Passw0rd!x' }, 'bad email'],
    [{ name: 'Valid', email: 'v@b.co', password: 'short' }, 'short password'],
    [{ name: 'Valid', email: 'v@b.co', password: 'x'.repeat(73) }, 'password over bcrypt limit'],
    [{}, 'empty body']
  ])('register validation: %#  (%s)', async (body) => {
    const res = await api().post('/auth/register').send(body);
    expect(res.status).toBe(400);
  });

  test('register cannot create an officer by sending role', async () => {
    const id = rand().toLowerCase();
    const res = await api().post('/auth/register').send({ name: 'Sneaky', email: `jest_${id}@test.local`, password: 'Passw0rd!x', role: 'officer' });
    expect(res.status).toBe(201);
    expect(res.body.user.role).toBe('driver');
    await pool.query('DELETE FROM users WHERE id = ?', [res.body.user.id]);
  });

  test('login works and gives the same error for wrong password and unknown email', async () => {
    const ok = await api().post('/auth/login').send({ email: alice.email, password: alice.password });
    expect(ok.status).toBe(200);
    const wrong = await api().post('/auth/login').send({ email: alice.email, password: 'Wrong-password1' });
    const unknown = await api().post('/auth/login').send({ email: 'nobody@test.local', password: 'Wrong-password1' });
    expect(wrong.status).toBe(401);
    expect(unknown.status).toBe(401);
    expect(wrong.body.error).toBe(unknown.body.error);
  });

  test('login is rate limited after repeated attempts (429)', async () => {
    process.env.TEST_RATE_LIMIT = '1';
    try {
      let last;
      for (let i = 0; i < 12; i++) {
        last = await api().post('/auth/login').send({ email: 'brute@test.local', password: 'Guess-number1' });
      }
      expect(last.status).toBe(429);
    } finally {
      delete process.env.TEST_RATE_LIMIT;
    }
  });
});

describe('token and role protection', () => {
  const paths = ['/vehicles', '/sessions', '/payments', '/notifications', '/auth/me', '/zones'];

  test.each(paths)('GET %s without a token is 401', async (p) => {
    expect((await api().get(p)).status).toBe(401);
  });

  test('garbage token is 401', async () => {
    expect((await api().get('/vehicles').set(bearer('not.a.jwt'))).status).toBe(401);
  });

  test('token signed with the wrong secret is 401', async () => {
    const forged = jwt.sign({ id: alice.id, role: 'officer' }, 'attacker-secret-attacker-secret-1234');
    expect((await api().get('/enforcement/payments').set(bearer(forged))).status).toBe(401);
  });

  test('"alg: none" token is 401', async () => {
    const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
    const none = `${b64({ alg: 'none', typ: 'JWT' })}.${b64({ id: alice.id, role: 'officer' })}.`;
    expect((await api().get('/enforcement/payments').set(bearer(none))).status).toBe(401);
  });

  test('expired token is 401', async () => {
    const old = jwt.sign({ id: alice.id, role: 'driver' }, process.env.JWT_SECRET, { expiresIn: -10 });
    expect((await api().get('/vehicles').set(bearer(old))).status).toBe(401);
  });

  test('driver cannot use officer endpoints (403)', async () => {
    expect((await api().get('/enforcement/lookup?plate=ABC123&zone_id=1').set(bearer(alice.token))).status).toBe(403);
    expect((await api().get('/enforcement/payments').set(bearer(alice.token))).status).toBe(403);
    expect((await api().get('/summons').set(bearer(alice.token))).status).toBe(403);
    expect((await api().post('/summons').set(bearer(alice.token)).send({})).status).toBe(403);
  });

  test('officer cannot use driver endpoints (403)', async () => {
    expect((await api().get('/vehicles').set(bearer(officer))).status).toBe(403);
    expect((await api().get('/sessions').set(bearer(officer))).status).toBe(403);
    expect((await api().get('/payments').set(bearer(officer))).status).toBe(403);
  });
});

describe('request hardening', () => {
  test('security headers are set and x-powered-by is hidden', async () => {
    const res = await api().get('/health');
    expect(res.headers['x-powered-by']).toBeUndefined();
    expect(res.headers['x-content-type-options']).toBe('nosniff');
  });

  test('cross-origin browsers are not allowed by default', async () => {
    const res = await api().get('/health').set('Origin', 'https://evil.example');
    expect(res.headers['access-control-allow-origin']).toBeUndefined();
  });

  test('malformed JSON is 400, not 500', async () => {
    const res = await api().post('/auth/login').set('Content-Type', 'application/json').send('{"email": ');
    expect(res.status).toBe(400);
  });

  test('oversized body is rejected (413)', async () => {
    const res = await api().post('/auth/login').send({ email: 'a@b.co', password: 'x'.repeat(20000) });
    expect(res.status).toBe(413);
  });

  test('unknown route is 404 JSON', async () => {
    const res = await api().get('/nope');
    expect(res.status).toBe(404);
    expect(res.body.error).toBeTruthy();
  });

  test('SQL injection in a plate query is rejected', async () => {
    const res = await api()
      .get('/enforcement/lookup')
      .query({ plate: "' OR '1'='1", zone_id: zone.id })
      .set(bearer(officer));
    expect(res.status).toBe(400);
  });
});

describe('vehicles', () => {
  test('plate is normalised and duplicates are rejected', async () => {
    const dup = await api().post('/vehicles').set(bearer(bob.token)).send({ plate_number: aliceCar.plate_number.toLowerCase() });
    expect(dup.status).toBe(409);
  });

  test('invalid plate is 400', async () => {
    const res = await api().post('/vehicles').set(bearer(alice.token)).send({ plate_number: 'AB$%^' });
    expect(res.status).toBe(400);
  });

  test("a driver cannot see, edit or delete another driver's vehicle", async () => {
    const list = await api().get('/vehicles').set(bearer(bob.token));
    expect(list.body.vehicles.find((v) => v.id === aliceCar.id)).toBeUndefined();
    const put = await api().put(`/vehicles/${aliceCar.id}`).set(bearer(bob.token)).send({ plate_number: 'HACKED1' });
    expect(put.status).toBe(404);
    const del = await api().delete(`/vehicles/${aliceCar.id}`).set(bearer(bob.token));
    expect(del.status).toBe(404);
  });

  test('a vehicle can be labelled with a colour, changed and cleared', async () => {
    const plate = `JT${rand()}`;
    const add = await api().post('/vehicles').set(bearer(bob.token)).send({ plate_number: plate, color: 'red' });
    expect(add.status).toBe(201);
    created.plates.push(add.body.vehicle.plate_number);
    expect(add.body.vehicle.color).toBe('red');

    const id = add.body.vehicle.id;
    const put = await api().put(`/vehicles/${id}`).set(bearer(bob.token)).send({ plate_number: plate, color: 'teal' });
    expect(put.body.vehicle.color).toBe('teal');
    const list = await api().get('/vehicles').set(bearer(bob.token));
    expect(list.body.vehicles.find((v) => v.id === id).color).toBe('teal');

    await api().put(`/vehicles/${id}`).set(bearer(bob.token)).send({ plate_number: plate });
    const cleared = await api().get('/vehicles').set(bearer(bob.token));
    expect(cleared.body.vehicles.find((v) => v.id === id).color).toBeNull();
  });

  test('only colours from the palette are accepted', async () => {
    for (const color of ['neon', '#ff0000', '<script>', 'RED', '']) {
      const res = await api().post('/vehicles').set(bearer(alice.token)).send({ plate_number: `JT${rand()}`, color });
      expect(res.status).toBe(400);
    }
  });

  test("alice's car gets a colour for the history tests below", async () => {
    const res = await api().put(`/vehicles/${aliceCar.id}`).set(bearer(alice.token)).send({ plate_number: aliceCar.plate_number, color: 'blue' });
    expect(res.status).toBe(200);
  });

  test('non-numeric id is 400', async () => {
    const res = await api().delete('/vehicles/abc').set(bearer(alice.token));
    expect(res.status).toBe(400);
  });
});

describe('parking sessions', () => {
  const book = (token, body) => api().post('/sessions').set(bearer(token)).send(body);
  let date;
  beforeAll(() => {
    date = bookableDate(2);
  });

  test('books a scheduled session and charges the zone rate', async () => {
    const res = await book(alice.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 90, date, start_at: '09:00' });
    expect(res.status).toBe(201);
    expect(res.body.session.status).toBe('SCHEDULED');
    expect(res.body.session.amount).toBeCloseTo(zone.rate_per_hour * 1.5, 2);

    const pay = await api().get('/payments').set(bearer(alice.token));
    const entry = pay.body.payments.find((p) => p.type === 'SESSION' && p.plate_number === aliceCar.plate_number);
    expect(entry).toBeDefined();
    expect(entry.vehicle_color).toBe('blue'); // History shows the plate in the vehicle's colour
    expect(entry.session_status).toBe('SCHEDULED'); // History shows the session's status and time range
    expect(entry.session_start).toBeTruthy();
    expect(entry.session_end).toBeTruthy();
  });

  test('overlapping session for the same vehicle is 409', async () => {
    const res = await book(alice.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 60, date, start_at: '10:00' });
    expect(res.status).toBe(409);
  });

  test("cannot book with another driver's vehicle", async () => {
    const res = await book(bob.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 60, date, start_at: '14:00' });
    expect(res.status).toBe(404);
  });

  test('unknown zone is 404', async () => {
    const res = await book(alice.token, { vehicle_id: aliceCar.id, zone_id: 999999, duration_minutes: 60, date, start_at: '16:00' });
    expect(res.status).toBe(404);
  });

  test.each([[0], [45], [630 + 30], [-30]])('duration %i is rejected', async (duration_minutes) => {
    const res = await book(alice.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes, date, start_at: '16:00' });
    expect(res.status).toBe(400);
  });

  test('string numbers and extra types are rejected', async () => {
    const res = await book(alice.token, { vehicle_id: String(aliceCar.id), zone_id: zone.id, duration_minutes: 60 });
    expect(res.status).toBe(400);
  });

  test('past date, too far ahead, invalid date and Sunday are rejected', async () => {
    const base = { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 60, start_at: '16:00' };
    expect((await book(alice.token, { ...base, date: '2020-01-06' })).status).toBe(400);
    expect((await book(alice.token, { ...base, date: bookableDate(30) })).status).toBe(400);
    expect((await book(alice.token, { ...base, date: '2026-02-30' })).status).toBe(400);
    expect((await book(alice.token, { ...base, date: nextSunday() })).status).toBe(400);
  });

  test('session running past closing time is rejected', async () => {
    const res = await book(alice.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 120, date: bookableDate(3), start_at: '17:30' });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/closing/i);
  });

  test('start before opening or after closing is rejected', async () => {
    const d = bookableDate(3);
    expect((await book(alice.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 60, date: d, start_at: '06:00' })).status).toBe(400);
    expect((await book(alice.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 60, date: d, start_at: '19:00' })).status).toBe(400);
  });

  describe('paying while parking is closed', () => {
    const dayjs = require('dayjs');
    const { inMY } = require('../src/utils/time');
    const before = process.env.CLOCK_OFFSET_MINUTES;

    // Move the server clock to a given Malaysia-time hour today
    const setClock = (hour) => {
      const target = inMY(dayjs()).hour(hour).minute(0).second(0);
      process.env.CLOCK_OFFSET_MINUTES = String(target.diff(dayjs(), 'minute'));
    };
    afterEach(() => {
      process.env.CLOCK_OFFSET_MINUTES = before;
    });

    test.each([[6, 'before opening'], [20, 'after closing']])(
      'without a start time at %i:00 (%s) it says parking is free and charges nothing',
      async (hour) => {
        setClock(hour);
        const res = await book(alice.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 60 });
        expect(res.status).toBe(400);
        expect(res.body.error).toMatch(/free/i);
        expect(res.body.error).toMatch(/no payment/i);
      }
    );

    test('with a chosen start time it can still be booked while closed', async () => {
      setClock(20);
      const d = bookableDate(5);
      const res = await book(alice.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 30, date: d, start_at: '15:00' });
      expect(res.status).toBe(201);
      expect(res.body.session.status).toBe('SCHEDULED');
    });
  });

  test('failed payment is 402 and creates no session', async () => {
    const d = bookableDate(4);
    const res = await book(alice.token, { vehicle_id: aliceCar.id, zone_id: zone.id, duration_minutes: 60, date: d, start_at: '13:00', simulate_failure: true });
    expect(res.status).toBe(402);
    const [rows] = await pool.query(
      "SELECT COUNT(*) c FROM parking_sessions WHERE vehicle_id = ? AND DATE(CONVERT_TZ(activation_at,'+00:00','+08:00')) = ?",
      [aliceCar.id, d]
    );
    expect(rows[0].c).toBe(0);
  });

  test("a driver only sees their own sessions", async () => {
    const mine = await api().get('/sessions').set(bearer(alice.token));
    const theirs = await api().get('/sessions').set(bearer(bob.token));
    expect(mine.body.sessions.length).toBeGreaterThan(0);
    expect(mine.body.sessions[0].vehicle_color).toBe('blue');
    expect(theirs.body.sessions).toHaveLength(0);
  });
});

describe('summons', () => {
  let summonsId;

  test('officer can list offences with server-side fines', async () => {
    const res = await api().get('/summons/offences').set(bearer(officer));
    expect(res.status).toBe(200);
    expect(res.body.offences.length).toBeGreaterThan(0);
  });

  test('officer issues a summons; the fine comes from the server, not the request', async () => {
    const res = await api()
      .post('/summons')
      .set(bearer(officer))
      .send({ plate_number: aliceCar.plate_number, zone_id: zone.id, offence_code: 'PROHIBITED_AREA', fine_amount: 1 });
    expect(res.status).toBe(201);
    expect(res.body.summons.fine_amount).toBe(50);
    expect(res.body.driver_notified).toBe(true);
    summonsId = res.body.summons.id;
  });

  test('the same summons within 30 minutes is a duplicate (409)', async () => {
    const res = await api()
      .post('/summons')
      .set(bearer(officer))
      .send({ plate_number: aliceCar.plate_number, zone_id: zone.id, offence_code: 'PROHIBITED_AREA' });
    expect(res.status).toBe(409);
  });

  test('invalid offence code and invalid plate are 400', async () => {
    const bad = { zone_id: zone.id };
    expect((await api().post('/summons').set(bearer(officer)).send({ ...bad, plate_number: 'ABC123', offence_code: 'FREE_STUFF' })).status).toBe(400);
    expect((await api().post('/summons').set(bearer(officer)).send({ ...bad, plate_number: '!!', offence_code: 'OBSTRUCTION' })).status).toBe(400);
  });

  test('?mine=true lists only the summonses this officer issued', async () => {
    const mine = await api().get('/summons?mine=true').set(bearer(officer));
    expect(mine.status).toBe(200);
    expect(mine.body.summons.some((s) => s.id === summonsId)).toBe(true);

    // A second officer who has issued nothing must see an empty list
    const [ins] = await pool.query(
      "INSERT INTO users (name, email, password_hash, role) VALUES ('Jest Officer', ?, 'x', 'officer')",
      [`jest_off_${rand().toLowerCase()}@test.local`]
    );
    created.userIds.push(ins.insertId);
    const other = jwt.sign({ id: ins.insertId, role: 'officer' }, process.env.JWT_SECRET, { algorithm: 'HS256' });
    const theirs = await api().get('/summons?mine=true').set(bearer(other));
    expect(theirs.status).toBe(200);
    expect(theirs.body.summons).toHaveLength(0);

    // Drivers still cannot use this endpoint
    expect((await api().get('/summons?mine=true').set(bearer(alice.token))).status).toBe(403);
  });

  test('the owner sees it, another driver does not', async () => {
    const a = await api().get('/summons/mine').set(bearer(alice.token));
    expect(a.body.unpaid_count).toBe(1);
    const b = await api().get('/summons/mine').set(bearer(bob.token));
    expect(b.body.summons).toHaveLength(0);
  });

  test("another driver cannot pay someone else's summons", async () => {
    const res = await api().post(`/summons/${summonsId}/pay`).set(bearer(bob.token)).send({});
    expect(res.status).toBe(404);
  });

  test('a failed payment leaves the summons unpaid (402)', async () => {
    const res = await api().post(`/summons/${summonsId}/pay`).set(bearer(alice.token)).send({ simulate_failure: true });
    expect(res.status).toBe(402);
    const a = await api().get('/summons/mine').set(bearer(alice.token));
    expect(a.body.unpaid_count).toBe(1);
  });

  test('pays once; paying again is 409', async () => {
    const ok = await api().post(`/summons/${summonsId}/pay`).set(bearer(alice.token)).send({});
    expect(ok.status).toBe(200);
    expect(ok.body.summons.status).toBe('PAID');
    const again = await api().post(`/summons/${summonsId}/pay`).set(bearer(alice.token)).send({});
    expect(again.status).toBe(409);
  });

  test("a paid summons shows up in history with the vehicle's colour", async () => {
    const pay = await api().get('/payments').set(bearer(alice.token));
    const entry = pay.body.payments.find((p) => p.type === 'SUMMONS' && p.plate_number === aliceCar.plate_number);
    expect(entry).toBeDefined();
    expect(entry.vehicle_color).toBe('blue');
  });

  test('two simultaneous payments only succeed once', async () => {
    const issue = await api()
      .post('/summons')
      .set(bearer(officer))
      .send({ plate_number: aliceCar.plate_number, zone_id: zone.id, offence_code: 'OBSTRUCTION' });
    const id = issue.body.summons.id;
    const [r1, r2] = await Promise.all([
      api().post(`/summons/${id}/pay`).set(bearer(alice.token)).send({}),
      api().post(`/summons/${id}/pay`).set(bearer(alice.token)).send({})
    ]);
    expect([r1.status, r2.status].sort()).toEqual([200, 409]);
    const [rows] = await pool.query("SELECT COUNT(*) c FROM payments WHERE type = 'SUMMONS' AND reference_id = ?", [id]);
    expect(rows[0].c).toBe(1);
  });
});

describe('enforcement lookup', () => {
  test('unregistered plate is reported as such', async () => {
    const res = await api().get('/enforcement/lookup').query({ plate: 'ZZ9999Q', zone_id: zone.id }).set(bearer(officer));
    expect(res.status).toBe(200);
    expect(res.body.registered).toBe(false);
  });

  test('missing or invalid zone id is rejected', async () => {
    expect((await api().get('/enforcement/lookup').query({ plate: 'ABC123' }).set(bearer(officer))).status).toBe(400);
    expect((await api().get('/enforcement/lookup').query({ plate: 'ABC123', zone_id: 999999 }).set(bearer(officer))).status).toBe(404);
  });
});

describe('notifications', () => {
  test("a driver cannot mark someone else's notification as read", async () => {
    const list = await api().get('/notifications').set(bearer(alice.token));
    expect(list.body.notifications.length).toBeGreaterThan(0); // from the summons above
    const id = list.body.notifications[0].id;
    expect((await api().patch(`/notifications/${id}/read`).set(bearer(bob.token))).status).toBe(404);
    expect((await api().patch(`/notifications/${id}/read`).set(bearer(alice.token))).status).toBe(200);
  });

  test('read-all clears the unread count', async () => {
    await api().post('/notifications/read-all').set(bearer(alice.token));
    const list = await api().get('/notifications').set(bearer(alice.token));
    expect(list.body.unread_count).toBe(0);
  });
});
