// Thin client for OpenWeatherMap "current weather" (free tier)
const demo = require('../utils/demoState');
const demoWeather = require('./demoWeather');
const API_URL = 'https://api.openweathermap.org/data/2.5/weather';
const TIMEOUT_MS = 8000;

// Demo mode can fake the weather, so it works even without an API key or internet
const isConfigured = () => Boolean(process.env.OPENWEATHER_API_KEY) || Boolean(demo.weatherScenario());

// Only wet weather is worth an alert to someone who parked outdoors:
// 2xx thunderstorm, 3xx drizzle, 5xx rain
const isAlertable = (code) => code >= 200 && code < 600;

async function currentWeather(lat, lon) {
  const fake = demo.weatherScenario();
  if (fake) return demoWeather.currentWeather(fake);

  const url = new URL(API_URL);
  url.searchParams.set('lat', lat);
  url.searchParams.set('lon', lon);
  url.searchParams.set('units', 'metric');
  url.searchParams.set('appid', process.env.OPENWEATHER_API_KEY);

  const res = await fetch(url, { signal: AbortSignal.timeout(TIMEOUT_MS) });
  if (!res.ok) throw new Error(`OpenWeatherMap responded ${res.status}`);
  const data = await res.json();
  const w = data.weather && data.weather[0];
  if (!w) throw new Error('OpenWeatherMap response had no weather data');
  return { code: w.id, main: w.main, description: w.description };
}

// ----- Forecast for the app's weather card -----
const FORECAST_URL = 'https://api.openweathermap.org/data/2.5/forecast';
const CACHE_MS = 10 * 60 * 1000; // one OpenWeatherMap lookup per zone per 10 minutes
const HOURS_SHOWN = 4; // 3-hour steps, so about the next 12 hours
const cache = new Map(); // zoneId -> { at, data }

async function getJson(base, lat, lon) {
  const url = new URL(base);
  url.searchParams.set('lat', lat);
  url.searchParams.set('lon', lon);
  url.searchParams.set('units', 'metric');
  url.searchParams.set('appid', process.env.OPENWEATHER_API_KEY);
  const res = await fetch(url, { signal: AbortSignal.timeout(TIMEOUT_MS) });
  if (!res.ok) throw new Error(`OpenWeatherMap responded ${res.status}`);
  return res.json();
}

const pick = (w) => ({ code: w.id, main: w.main, description: w.description });

// Current conditions plus the next few 3-hour forecast steps for one zone.
// Results are cached so many drivers in the same zone cost one API call, and the
// API key never leaves the server.
async function zoneWeather(zone) {
  const fake = demo.weatherScenario();
  if (fake) return demoWeather.zoneWeather(fake); // demo mode: no cache, no network

  const hit = cache.get(zone.id);
  if (hit && Date.now() - hit.at < CACHE_MS) return hit.data;

  const [cur, fc] = await Promise.all([
    getJson(API_URL, zone.latitude, zone.longitude),
    getJson(FORECAST_URL, zone.latitude, zone.longitude)
  ]);
  const w = cur.weather && cur.weather[0];
  if (!w || !Array.isArray(fc.list)) throw new Error('OpenWeatherMap response had no weather data');

  const data = {
    current: {
      ...pick(w),
      temp: Math.round(cur.main.temp),
      feels_like: Math.round(cur.main.feels_like)
    },
    hours: fc.list
      .filter((e) => e.weather && e.weather[0] && e.dt * 1000 > Date.now())
      .slice(0, HOURS_SHOWN)
      .map((e) => ({
        time: new Date(e.dt * 1000).toISOString(),
        temp: Math.round(e.main.temp),
        rain_chance: Math.round((e.pop || 0) * 100),
        ...pick(e.weather[0])
      })),
    updated_at: new Date().toISOString()
  };
  cache.set(zone.id, { at: Date.now(), data });
  return data;
}

const clearCache = () => cache.clear();

module.exports = { isConfigured, isAlertable, currentWeather, zoneWeather, clearCache };
