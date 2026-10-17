const dayjs = require('dayjs');
const utc = require('dayjs/plugin/utc');
const timezone = require('dayjs/plugin/timezone');
dayjs.extend(utc);
dayjs.extend(timezone);

const TZ = 'Asia/Kuala_Lumpur';

// Convert any date to Malaysia time
const inMY = (d) => dayjs(d).tz(TZ);

// Build a Malaysia-time moment from '2026-08-10' and '08:00:00'
const atMY = (dateStr, timeStr) => dayjs.tz(`${dateStr} ${timeStr}`, TZ);

// Format for MySQL DATETIME columns (stored in UTC)
const toSql = (d) => dayjs(d).utc().format('YYYY-MM-DD HH:mm:ss');

module.exports = { TZ, inMY, atMY, toSql };