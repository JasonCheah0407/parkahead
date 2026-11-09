const { api, pool, bearer, rand, registerDriver, loginOfficer, addVehicle, cleanup } = require('./helpers');
const notifications = require('../src/services/notificationService');
const { warnExpiringSessions } = require('../src/jobs/sessionJobs');

let alice, bob, officer, aliceCar;
const put = (token, body) => api().put('/users/me/notification-settings').set(bearer(token)).send(body);
const get = (token) => api().get('/users/me/notification-settings').set(bearer(token));
const inboxCount = async (userId, type) =>
  (await pool.query('SELECT COUNT(*) c FROM notifications WHERE user_id = ? AND type = ?', [userId, type]))[0][0].c;

beforeAll(async () => {
  alice = await registerDriver();
  bob = await registerDriver();
  officer = await loginOfficer();
  aliceCar = await addVehicle(alice);
});

afterAll(async () => {
  await cleanup();
  await pool.end();
});

describe('notification settings API', () => {
  test('requires a driver token', async () => {
    expect((await api().get('/users/me/notification-settings')).status).toBe(401);
    expect((await get(officer)).status).toBe(403);
    expect((await put(officer, { summons: false })).status).toBe(403);
  });

  test('everything is on by default, warning time is 10 minutes', async () => {
    const res = await get(alice.token);
    expect(res.status).toBe(200);
    expect(res.body.settings).toEqual({
      session_started: true,
      session_expiring: true,
      session_expired: true,
      summons: true,
      weather: true,
      expiry_warn_minutes: 10
    });
  });

  test('a partial update changes only what was sent and persists', async () => {
    const res = await put(alice.token, { weather: false, expiry_warn_minutes: 15 });
    expect(res.status).toBe(200);
    expect(res.body.settings).toMatchObject({ weather: false, expiry_warn_minutes: 15, summons: true, session_started: true });
    expect((await get(alice.token)).body.settings.weather).toBe(false);
  });

  test("one driver's choices do not affect another's", async () => {
    expect((await get(bob.token)).body.settings).toMatchObject({ weather: true, expiry_warn_minutes: 10 });
  });

  test.each([[{ expiry_warn_minutes: 7 }], [{ expiry_warn_minutes: '10' }], [{ summons: 'no' }], [{ weather: 1 }]])(
    'rejects invalid input %j',
    async (body) => {
      expect((await put(alice.token, body)).status).toBe(400);
    }
  );

  test('unknown fields are ignored, not stored', async () => {
    const res = await put(alice.token, { role: 'officer', notify_summons: 0 });
    expect(res.status).toBe(200);
    expect(res.body.settings.summons).toBe(true);
    const me = await api().get('/auth/me').set(bearer(alice.token));
    expect(me.body.user.role).toBe('driver');
  });
});

describe('notifications respect the choices', () => {
  const note = (type) => ({ type, title: 'Test', body: 'Test body', data: {} });

  test('a type that is switched off is neither saved nor sent', async () => {
    await put(alice.token, { session_started: false });
    const sent = await notifications.send(alice.id, note('session_started'));
    expect(sent).toBe(false);
    expect(await inboxCount(alice.id, 'session_started')).toBe(0);
  });

  test('a type that is on is saved', async () => {
    await put(alice.token, { session_expired: true });
    expect(await notifications.send(alice.id, note('session_expired'))).toBe(true);
    expect(await inboxCount(alice.id, 'session_expired')).toBe(1);
  });

  test('switching a type back on starts delivering again', async () => {
    await put(alice.token, { session_started: true });
    expect(await notifications.send(alice.id, note('session_started'))).toBe(true);
  });

  test('turning one type off leaves the others alone, and unlisted types always send', async () => {
    await put(alice.token, { weather: false });
    expect(await notifications.send(alice.id, note('weather_alert'))).toBe(false);
    expect(await notifications.send(alice.id, note('session_expiring'))).toBe(true);
    expect(await notifications.send(alice.id, note('something_new'))).toBe(true);
  });

  test('summons: owner turned them off, so the officer is told no notification was sent', async () => {
    await put(alice.token, { summons: false });
    const issue = await api()
      .post('/summons')
      .set(bearer(officer))
      .send({ plate_number: aliceCar.plate_number, zone_id: 1, offence_code: 'PROHIBITED_AREA' });
    expect(issue.status).toBe(201);
    expect(issue.body.driver_notified).toBe(false);
    expect(await inboxCount(alice.id, 'summons')).toBe(0);

    // The summons itself still exists and is visible to the driver
    const mine = await api().get('/summons/mine').set(bearer(alice.token));
    expect(mine.body.unpaid_count).toBe(1);
  });
});

describe('"ending soon" warning uses each driver\'s own lead time', () => {
  // Sessions in a made-up time far from any real data, so this cannot touch real sessions
  const END = '2031-01-01 12:00:00';
  const at = (minutesBefore) => {
    const d = new Date(`${END.replace(' ', 'T')}Z`);
    d.setUTCMinutes(d.getUTCMinutes() - minutesBefore);
    return d.toISOString().slice(0, 19).replace('T', ' ');
  };
  let sessionId;

  beforeAll(async () => {
    const [ins] = await pool.query(
      `INSERT INTO parking_sessions (vehicle_id, zone_id, activation_at, start_time, end_time, duration_minutes, status, amount)
       VALUES (?, 1, '2031-01-01 10:00:00', '2031-01-01 10:00:00', ?, 120, 'ACTIVE', 1)`,
      [aliceCar.id, END]
    );
    sessionId = ins.insertId;
  });

  const flagged = async () =>
    (await pool.query('SELECT expiry_warned FROM parking_sessions WHERE id = ?', [sessionId]))[0][0].expiry_warned;

  test('12 minutes before the end: not yet for a 10-minute driver', async () => {
    await put(alice.token, { expiry_warn_minutes: 10 });
    const warned = await warnExpiringSessions(at(12));
    expect(warned.map((s) => s.id)).not.toContain(sessionId);
    expect(await flagged()).toBe(0);
  });

  test('12 minutes before the end: yes for a 15-minute driver, and only once', async () => {
    await put(alice.token, { expiry_warn_minutes: 15 });
    const first = await warnExpiringSessions(at(12));
    expect(first.map((s) => s.id)).toContain(sessionId);
    expect(await flagged()).toBe(1);
    const again = await warnExpiringSessions(at(11));
    expect(again.map((s) => s.id)).not.toContain(sessionId);
  });

  test('a 5-minute driver is not warned at 6 minutes, but is at 4', async () => {
    await put(alice.token, { expiry_warn_minutes: 5 });
    await pool.query('UPDATE parking_sessions SET expiry_warned = 0 WHERE id = ?', [sessionId]);
    expect((await warnExpiringSessions(at(6))).map((s) => s.id)).not.toContain(sessionId);
    expect((await warnExpiringSessions(at(4))).map((s) => s.id)).toContain(sessionId);
  });

  afterAll(async () => {
    await pool.query('DELETE FROM parking_sessions WHERE id = ?', [sessionId]);
  });
});
