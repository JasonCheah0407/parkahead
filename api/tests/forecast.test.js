const { api, pool, bearer, registerDriver, loginOfficer, cleanup } = require('./helpers');
const weather = require('../src/services/weatherService');

let driver, officer, zone, fetchMock;

const nowSec = () => Math.floor(Date.now() / 1000);
const owm = (url) => {
  if (String(url).includes('/forecast')) {
    return {
      list: [
        { dt: nowSec() - 3600, main: { temp: 30 }, weather: [{ id: 800, main: 'Clear', description: 'clear sky' }], pop: 0 }, // already past
        { dt: nowSec() + 3600, main: { temp: 29.6 }, weather: [{ id: 500, main: 'Rain', description: 'light rain' }], pop: 0.65 },
        { dt: nowSec() + 14400, main: { temp: 28 }, weather: [{ id: 801, main: 'Clouds', description: 'few clouds' }], pop: 0.1 },
        { dt: nowSec() + 25200, main: { temp: 27 }, weather: [{ id: 800, main: 'Clear', description: 'clear sky' }], pop: 0 },
        { dt: nowSec() + 36000, main: { temp: 26 }, weather: [{ id: 800, main: 'Clear', description: 'clear sky' }], pop: 0 },
        { dt: nowSec() + 46800, main: { temp: 26 }, weather: [{ id: 800, main: 'Clear', description: 'clear sky' }], pop: 0 }
      ]
    };
  }
  return { main: { temp: 31.4, feels_like: 36.2 }, weather: [{ id: 802, main: 'Clouds', description: 'scattered clouds' }] };
};

beforeAll(async () => {
  process.env.OPENWEATHER_API_KEY = 'test-key-123';
  driver = await registerDriver();
  officer = await loginOfficer();
  [[zone]] = await pool.query('SELECT id, name FROM parking_zones ORDER BY id LIMIT 1');
});

beforeEach(() => {
  weather.clearCache();
  fetchMock = jest.spyOn(global, 'fetch').mockImplementation(async (url) => ({ ok: true, status: 200, json: async () => owm(url) }));
});

afterEach(() => jest.restoreAllMocks());

afterAll(async () => {
  await cleanup();
  await pool.end();
});

describe('GET /weather', () => {
  test('requires a token, and officers can read it too', async () => {
    expect((await api().get(`/weather?zone_id=${zone.id}`)).status).toBe(401);
    expect((await api().get(`/weather?zone_id=${zone.id}`).set(bearer(officer))).status).toBe(200);
  });

  test('rejects a missing, bad or unknown zone id', async () => {
    expect((await api().get('/weather').set(bearer(driver.token))).status).toBe(400);
    expect((await api().get('/weather?zone_id=abc').set(bearer(driver.token))).status).toBe(400);
    expect((await api().get('/weather?zone_id=999999').set(bearer(driver.token))).status).toBe(404);
  });

  test('returns current weather and the next few hours, skipping past entries', async () => {
    const res = await api().get(`/weather?zone_id=${zone.id}`).set(bearer(driver.token));
    expect(res.status).toBe(200);
    expect(res.body.zone).toEqual({ id: zone.id, name: zone.name });
    expect(res.body.current).toMatchObject({ code: 802, temp: 31, feels_like: 36 });
    expect(res.body.hours).toHaveLength(4);
    expect(res.body.hours[0]).toMatchObject({ code: 500, temp: 30, rain_chance: 65 });
    expect(new Date(res.body.hours[0].time).getTime()).toBeGreaterThan(Date.now());
  });

  test('never exposes the API key and sends it only to OpenWeatherMap', async () => {
    const res = await api().get(`/weather?zone_id=${zone.id}`).set(bearer(driver.token));
    expect(JSON.stringify(res.body)).not.toContain('test-key-123');
    for (const [url] of fetchMock.mock.calls) {
      expect(String(url)).toContain('api.openweathermap.org');
    }
  });

  test('caches per zone: a second request makes no new OpenWeatherMap calls', async () => {
    await api().get(`/weather?zone_id=${zone.id}`).set(bearer(driver.token));
    const calls = fetchMock.mock.calls.length;
    expect(calls).toBe(2); // current + forecast
    await api().get(`/weather?zone_id=${zone.id}`).set(bearer(driver.token));
    expect(fetchMock.mock.calls.length).toBe(calls);
  });

  test('a failing weather service gives a clean 502, not a crash', async () => {
    fetchMock.mockImplementation(async () => ({ ok: false, status: 401, json: async () => ({}) }));
    const errors = jest.spyOn(console, 'error').mockImplementation(() => {});
    const res = await api().get(`/weather?zone_id=${zone.id}`).set(bearer(driver.token));
    expect(res.status).toBe(502);
    expect(res.body.error).toMatch(/not available/i);
    errors.mockRestore();
  });

  test('without an API key it is 503', async () => {
    const key = process.env.OPENWEATHER_API_KEY;
    delete process.env.OPENWEATHER_API_KEY;
    const res = await api().get(`/weather?zone_id=${zone.id}`).set(bearer(driver.token));
    process.env.OPENWEATHER_API_KEY = key;
    expect(res.status).toBe(503);
  });
});
