// No real push notifications from these tests
jest.mock('../src/config/firebase', () => ({ getMessaging: () => null }));

const dayjs = require('dayjs');
const { api, pool, bearer, registerDriver, loginOfficer, addVehicle, cleanup } = require('./helpers');
const demoState = require('../src/utils/demoState');
const weather = require('../src/services/weatherService');
const { inMY } = require('../src/utils/time');

let driver, officer, zone;
const post = (path, token, body) => api().post(path).set(bearer(token)).send(body);
const inbox = async (userId, type) =>
  (await pool.query('SELECT COUNT(*) c FROM notifications WHERE user_id = ? AND type = ?', [userId, type]))[0][0].c;

beforeAll(async () => {
  driver = await registerDriver();
  officer = await loginOfficer();
  [[zone]] = await pool.query('SELECT id FROM parking_zones ORDER BY id LIMIT 1');
});

afterEach(() => {
  demoState.reset();
  weather.clearCache();
  jest.restoreAllMocks();
});

afterAll(async () => {
  delete process.env.DEMO_MODE;
  await cleanup();
  await pool.end();
});

describe('demo mode switched off (the default)', () => {
  beforeEach(() => delete process.env.DEMO_MODE);

  test('every demo route answers 404, as if it did not exist', async () => {
    expect((await api().get('/demo/state').set(bearer(driver.token))).status).toBe(404);
    expect((await post('/demo/clock', driver.token, { advance_minutes: 60 })).status).toBe(404);
    expect((await post('/demo/weather', driver.token, { scenario: 'rain_now' })).status).toBe(404);
    expect((await post('/demo/scenario', driver.token, { name: 'reset' })).status).toBe(404);
  });

  test('the clock and the weather are not affected even if state was set', async () => {
    demoState.setOffsetMinutes(600);
    demoState.setWeatherScenario('thunderstorm');
    expect(demoState.offsetMinutes()).toBe(0);
    expect(demoState.weatherScenario()).toBeNull();
  });
});

describe('demo mode switched on', () => {
  beforeEach(() => {
    process.env.DEMO_MODE = 'true';
  });

  test('requires a login', async () => {
    expect((await api().get('/demo/state')).status).toBe(401);
  });

  test('state starts at real time with no fake weather', async () => {
    const res = await api().get('/demo/state').set(bearer(driver.token));
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ enabled: true, offset_minutes: 0, weather_scenario: null });
    expect(res.body.weather_scenarios).toContain('rain_soon');
  });

  describe('clock', () => {
    test('advance and reset', async () => {
      const adv = await post('/demo/clock', officer, { advance_minutes: 90 });
      expect(adv.status).toBe(200);
      expect(adv.body.offset_minutes).toBe(90);
      expect(dayjs(adv.body.now).diff(dayjs(adv.body.real_now), 'minute')).toBe(90);

      const more = await post('/demo/clock', officer, { advance_minutes: 30 });
      expect(more.body.offset_minutes).toBe(120);

      const back = await post('/demo/clock', officer, { reset: true });
      expect(back.body.offset_minutes).toBe(0);
    });

    test('set_to jumps to a Malaysia-time moment', async () => {
      const target = inMY(dayjs()).add(2, 'day').hour(8).minute(55).second(0);
      const res = await post('/demo/clock', officer, { set_to: target.format('YYYY-MM-DD HH:mm') });
      expect(res.status).toBe(200);
      expect(Math.abs(inMY(res.body.now).diff(target, 'minute'))).toBeLessThanOrEqual(1);
    });

    test.each([
      [{}, 'nothing sent'],
      [{ reset: true, advance_minutes: 5 }, 'two options'],
      [{ set_to: '09:00' }, 'bad format'],
      [{ set_to: '2026-02-30 10:00' }, 'impossible date'],
      [{ advance_minutes: 99999999 }, 'too far'],
      [{ advance_minutes: 1.5 }, 'not a whole number']
    ])('rejects %j (%s)', async (body) => {
      expect((await post('/demo/clock', officer, body)).status).toBe(400);
    });

    test('the booking rules follow the demo clock: closed at 8 PM, so "park now" is free', async () => {
      const car = await addVehicle(driver);
      const eight = inMY(dayjs()).hour(20).minute(0).second(0);
      await post('/demo/clock', officer, { set_to: eight.format('YYYY-MM-DD HH:mm') });
      const res = await post('/sessions', driver.token, { vehicle_id: car.id, zone_id: zone.id, duration_minutes: 60 });
      expect(res.status).toBe(400);
      expect(res.body.error).toMatch(/free/i);
    });
  });

  describe('weather', () => {
    test('rain_soon: sunny now, rain on the way, with no call to OpenWeatherMap', async () => {
      const fetchSpy = jest.spyOn(global, 'fetch');
      const set = await post('/demo/weather', officer, { scenario: 'rain_soon' });
      expect(set.body.weather_scenario).toBe('rain_soon');

      const res = await api().get(`/weather?zone_id=${zone.id}`).set(bearer(driver.token));
      expect(res.status).toBe(200);
      expect(res.body.current.code).toBe(800); // sunny now
      const wet = res.body.hours.find((h) => h.code >= 500 && h.code < 600);
      expect(wet.rain_chance).toBeGreaterThanOrEqual(50);
      expect(fetchSpy).not.toHaveBeenCalled();
    });

    test('works without an API key or internet', async () => {
      const key = process.env.OPENWEATHER_API_KEY;
      delete process.env.OPENWEATHER_API_KEY;
      await post('/demo/weather', officer, { scenario: 'thunderstorm' });
      const res = await api().get(`/weather?zone_id=${zone.id}`).set(bearer(driver.token));
      process.env.OPENWEATHER_API_KEY = key;
      expect(res.status).toBe(200);
      expect(res.body.current.main).toBe('Thunderstorm');
    });

    test('"real" goes back to the real forecast', async () => {
      await post('/demo/weather', officer, { scenario: 'cloudy' });
      const back = await post('/demo/weather', officer, { scenario: 'real' });
      expect(back.body.weather_scenario).toBeNull();
    });

    test('rejects an unknown scenario', async () => {
      expect((await post('/demo/weather', officer, { scenario: 'snowstorm' })).status).toBe(400);
    });
  });

  describe('scenarios for a driver', () => {
    let driver, car; // a fresh driver with exactly one vehicle, so "first vehicle" is unambiguous
    const realKey = process.env.OPENWEATHER_API_KEY;

    beforeAll(async () => {
      driver = await registerDriver();
      car = await addVehicle(driver);
      // The scenarios run the background jobs, including the weather job. Without a key the job
      // only acts on the fake weather a test sets itself, never on today's real forecast.
      delete process.env.OPENWEATHER_API_KEY;
    });
    afterAll(() => {
      process.env.OPENWEATHER_API_KEY = realKey;
    });

    test('are for drivers only, and the name must be known', async () => {
      expect((await post('/demo/scenario', officer, { name: 'reset' })).status).toBe(403);
      expect((await post('/demo/scenario', driver.token, { name: 'explode' })).status).toBe(400);
    });

    test('needs a vehicle', async () => {
      const lonely = await registerDriver();
      expect((await post('/demo/scenario', lonely.token, { name: 'ending_soon' })).status).toBe(400);
    });

    test('ending_soon makes an active session that ends in minutes, and the warning arrives', async () => {
      const res = await post('/demo/scenario', driver.token, { name: 'ending_soon', minutes: 2 });
      expect(res.status).toBe(201);

      const list = await api().get('/sessions').set(bearer(driver.token));
      const s = list.body.sessions.find((x) => x.vehicle_id === car.id);
      expect(s.status).toBe('ACTIVE');
      expect(dayjs(s.end_time).diff(dayjs(), 'minute', true)).toBeGreaterThan(0.5);
      expect(dayjs(s.end_time).diff(dayjs(), 'minute', true)).toBeLessThan(3);

      expect(await inbox(driver.id, 'session_expiring')).toBe(1); // jobs ran straight away

      const pay = await api().get('/payments').set(bearer(driver.token));
      expect(pay.body.payments.some((p) => p.type === 'SESSION')).toBe(true);
    });

    test('will not stack a second session on the same vehicle', async () => {
      const res = await post('/demo/scenario', driver.token, { name: 'starting_soon' });
      expect(res.status).toBe(409);
    });

    test('a weather alert reaches the parked driver, and can be sent again for a repeat demo', async () => {
      await post('/demo/weather', officer, { scenario: 'rain_now', send_alert: true });
      expect(await inbox(driver.id, 'weather_alert')).toBe(1);
      await post('/demo/weather', officer, { scenario: 'rain_now', send_alert: true });
      expect(await inbox(driver.id, 'weather_alert')).toBe(2);
    });

    test('reset clears only this driver\'s data', async () => {
      const other = await registerDriver();
      const otherCar = await addVehicle(other);
      await post('/demo/scenario', other.token, { name: 'starting_soon' });

      const res = await post('/demo/scenario', driver.token, { name: 'reset' });
      expect(res.status).toBe(200);
      const mine = await api().get('/sessions').set(bearer(driver.token));
      expect(mine.body.sessions).toHaveLength(0);
      expect(await inbox(driver.id, 'session_expiring')).toBe(0);

      const theirs = await api().get('/sessions').set(bearer(other.token));
      expect(theirs.body.sessions.some((x) => x.vehicle_id === otherCar.id)).toBe(true);
    });

    test('starting_soon makes a scheduled session', async () => {
      const res = await post('/demo/scenario', driver.token, { name: 'starting_soon', minutes: 5 });
      expect(res.status).toBe(201);
      const list = await api().get('/sessions').set(bearer(driver.token));
      expect(list.body.sessions[0].status).toBe('SCHEDULED');
    });
  });
});
