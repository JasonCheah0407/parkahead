// Made-up weather for demo mode, in the same shape the real forecast produces
const clock = require('../utils/clock');

const SCENARIOS = ['clear', 'cloudy', 'rain_now', 'rain_soon', 'thunderstorm'];

const W = {
  clear: { code: 800, main: 'Clear', description: 'clear sky' },
  fewClouds: { code: 801, main: 'Clouds', description: 'few clouds' },
  cloudy: { code: 803, main: 'Clouds', description: 'broken clouds' },
  lightRain: { code: 500, main: 'Rain', description: 'light rain' },
  rain: { code: 501, main: 'Rain', description: 'moderate rain' },
  heavyRain: { code: 502, main: 'Rain', description: 'heavy intensity rain' },
  storm: { code: 211, main: 'Thunderstorm', description: 'thunderstorm' }
};

// [weather, temperature, rain chance %] for the next four steps, 3 hours apart
const PLANS = {
  clear: { now: [W.clear, 33], steps: [[W.clear, 34, 0], [W.clear, 33, 0], [W.fewClouds, 30, 5], [W.clear, 28, 0]] },
  cloudy: { now: [W.cloudy, 30], steps: [[W.cloudy, 30, 10], [W.cloudy, 29, 15], [W.fewClouds, 28, 10], [W.clear, 27, 0]] },
  rain_now: { now: [W.rain, 26], steps: [[W.lightRain, 26, 85], [W.rain, 25, 90], [W.lightRain, 25, 70], [W.cloudy, 26, 30]] },
  // sunny now, rain on the way: the "rain warning on a sunny day" demo
  rain_soon: { now: [W.clear, 33], steps: [[W.clear, 32, 20], [W.heavyRain, 26, 90], [W.rain, 25, 85], [W.cloudy, 27, 30]] },
  thunderstorm: { now: [W.storm, 27], steps: [[W.storm, 26, 95], [W.heavyRain, 25, 90], [W.lightRain, 25, 60], [W.cloudy, 27, 25]] }
};

const isScenario = (s) => SCENARIOS.includes(s);

// What the weather card shows
function zoneWeather(scenario) {
  const plan = PLANS[scenario];
  const now = clock.now();
  const [cw, ct] = plan.now;
  return {
    current: { code: cw.code, main: cw.main, description: cw.description, temp: ct, feels_like: ct + 3 },
    hours: plan.steps.map(([w, temp, rain], i) => ({
      time: now.add(1 + i * 3, 'hour').toISOString(),
      temp,
      rain_chance: rain,
      code: w.code,
      main: w.main,
      description: w.description
    })),
    updated_at: now.toISOString()
  };
}

// What the weather alert job checks
function currentWeather(scenario) {
  const [w] = PLANS[scenario].now;
  return { code: w.code, main: w.main, description: w.description };
}

module.exports = { SCENARIOS, isScenario, zoneWeather, currentWeather };
