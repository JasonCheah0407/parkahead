const dayjs = require('dayjs');
const demo = require('./demoState');

function now() {
  // Demo mode (explicitly switched on) can move the clock live, even in production mode
  if (demo.enabled()) return dayjs().add(demo.offsetMinutes(), 'minute');
  if (process.env.NODE_ENV === 'production') return dayjs();
  const offset = Number(process.env.CLOCK_OFFSET_MINUTES || 0);
  return dayjs().add(offset, 'minute');
}

module.exports = { now };
