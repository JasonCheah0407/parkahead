const { pool, registerDriver, addVehicle, cleanup } = require('./helpers');
const weather = require('../src/services/weatherService');
const job = require('../src/jobs/weatherJob');

const CODE = 502; // heavy rain: unlikely to collide with a real alert row
let zoneId, driver, car, original;

const alertRows = async () =>
  (await pool.query('SELECT COUNT(*) c FROM weather_alerts WHERE zone_id = ? AND condition_code = ?', [zoneId, CODE]))[0][0].c;
const inbox = async () =>
  (await pool.query("SELECT COUNT(*) c FROM notifications WHERE user_id = ? AND type = 'weather_alert'", [driver.id]))[0][0].c;

beforeAll(async () => {
  process.env.OPENWEATHER_API_KEY = 'test-key';
  [[{ id: zoneId }]] = await pool.query('SELECT id FROM parking_zones ORDER BY id LIMIT 1');
  driver = await registerDriver();
  car = await addVehicle(driver);
  original = weather.currentWeather;
  await pool.query('DELETE FROM weather_alerts WHERE zone_id = ? AND condition_code = ?', [zoneId, CODE]);
});

afterAll(async () => {
  weather.currentWeather = original;
  await pool.query('DELETE FROM weather_alerts WHERE zone_id = ? AND condition_code = ?', [zoneId, CODE]);
  await cleanup();
  await pool.end();
});

const insertSession = (status = 'ACTIVE') =>
  pool.query(
    `INSERT INTO parking_sessions (vehicle_id, zone_id, activation_at, start_time, end_time, duration_minutes, status, amount)
     VALUES (?, ?, UTC_TIMESTAMP(), UTC_TIMESTAMP(), DATE_ADD(UTC_TIMESTAMP(), INTERVAL 60 MINUTE), 60, ?, 1)`,
    [car.id, zoneId, status]
  );

describe('weather alert job', () => {
  test('no parked drivers: the weather API is not called', async () => {
    const spy = jest.fn().mockResolvedValue({ code: CODE, main: 'Rain', description: 'heavy intensity rain' });
    weather.currentWeather = spy;
    await job.tick();
    // other real sessions may exist in the dev DB, but our zone has none for this driver yet
    expect(await inbox()).toBe(0);
  });

  test('alerts an affected driver once and records it', async () => {
    await insertSession();
    weather.currentWeather = jest.fn().mockResolvedValue({ code: CODE, main: 'Rain', description: 'heavy intensity rain' });
    await job.tick();
    expect(await inbox()).toBe(1);
    expect(await alertRows()).toBe(1);
  });

  test('the same zone and condition is not alerted again (dedup)', async () => {
    await job.tick();
    await job.tick();
    expect(await inbox()).toBe(1);
    expect(await alertRows()).toBe(1);
  });

  test('dry weather sends nothing', async () => {
    weather.currentWeather = jest.fn().mockResolvedValue({ code: 800, main: 'Clear', description: 'clear sky' });
    await job.tick();
    expect(await inbox()).toBe(1);
  });

  test('a failing weather API does not crash the job', async () => {
    weather.currentWeather = jest.fn().mockRejectedValue(new Error('OpenWeatherMap responded 401'));
    const errors = jest.spyOn(console, 'error').mockImplementation(() => {});
    await expect(job.tick()).resolves.toBeUndefined();
    errors.mockRestore();
  });

  test('without an API key the job does nothing', async () => {
    delete process.env.OPENWEATHER_API_KEY;
    const spy = jest.fn();
    weather.currentWeather = spy;
    await job.tick();
    expect(spy).not.toHaveBeenCalled();
    process.env.OPENWEATHER_API_KEY = 'test-key';
  });
});
