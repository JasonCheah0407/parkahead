const dayjs = require('dayjs');

function now() {
  if (process.env.NODE_ENV === 'production') return dayjs();
  const offset = Number(process.env.CLOCK_OFFSET_MINUTES || 0);
  return dayjs().add(offset, 'minute');
}

module.exports = { now };