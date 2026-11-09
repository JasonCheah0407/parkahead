// Demo mode: lets you fake the time and the weather live, for presentations and testing.
// Everything here is inert unless the server is started with DEMO_MODE=true.
// Never enable it on a server real users depend on: it moves the clock for everyone.
const state = { offsetMinutes: 0, weatherScenario: null };

const enabled = () => process.env.DEMO_MODE === 'true';

module.exports = {
  enabled,
  offsetMinutes: () => (enabled() ? state.offsetMinutes : 0),
  weatherScenario: () => (enabled() ? state.weatherScenario : null),
  setOffsetMinutes: (n) => {
    state.offsetMinutes = n;
  },
  setWeatherScenario: (s) => {
    state.weatherScenario = s;
  },
  reset: () => {
    state.offsetMinutes = 0;
    state.weatherScenario = null;
  }
};
