const pool = require('../config/db');
const clock = require('../utils/clock');
const { toSql } = require('../utils/time');
const notifications = require('../services/notificationService');
const weather = require('../services/weatherService');

// Same zone + same condition is not re-sent inside this window
const DEDUP_HOURS = 3;
// Warn drivers whose session is active, or starts within this many hours
const LOOKAHEAD_HOURS = 3;

let running = false;

async function recentlyAlerted(zoneId, code, sinceSql) {
  const [rows] = await pool.execute(
    'SELECT id FROM weather_alerts WHERE zone_id = ? AND condition_code = ? AND sent_at > ? LIMIT 1',
    [zoneId, code, sinceSql]
  );
  return rows.length > 0;
}

// Drivers with a live or soon-to-start session in this zone
async function affectedSessions(zoneId, nowSql, laterSql) {
  const [rows] = await pool.execute(
    `SELECT s.id, v.user_id, v.plate_number
     FROM parking_sessions s
     JOIN vehicles v ON v.id = s.vehicle_id
     WHERE s.zone_id = ? AND s.status IN ('SCHEDULED','ACTIVE')
       AND s.activation_at <= ?
       AND (s.end_time IS NULL OR s.end_time > ?)`,
    [zoneId, laterSql, nowSql]
  );
  return rows;
}

async function checkZone(zone, now) {
  const nowSql = toSql(now);
  const laterSql = toSql(now.add(LOOKAHEAD_HOURS, 'hour'));
  const sinceSql = toSql(now.subtract(DEDUP_HOURS, 'hour'));

  const sessions = await affectedSessions(zone.id, nowSql, laterSql);
  if (sessions.length === 0) return 0; // nobody to warn: skip the API call

  const w = await weather.currentWeather(zone.latitude, zone.longitude);
  if (!weather.isAlertable(w.code)) return 0;
  if (await recentlyAlerted(zone.id, w.code, sinceSql)) return 0;

  // Record first so an overlapping run or a restart cannot send it twice
  await pool.execute('INSERT INTO weather_alerts (zone_id, condition_code, sent_at) VALUES (?, ?, ?)', [
    zone.id,
    w.code,
    nowSql
  ]);

  // One notification per driver, even with several vehicles/sessions here
  const users = [...new Set(sessions.map((s) => s.user_id))];
  await Promise.all(
    users.map((userId) =>
      notifications.send(userId, {
        type: 'weather_alert',
        title: 'Weather alert',
        body: `${w.description.charAt(0).toUpperCase()}${w.description.slice(1)} at ${zone.name}. Take cover or check on your vehicle.`,
        data: { zoneId: zone.id, conditionCode: w.code }
      })
    )
  );
  return users.length;
}

async function tick() {
  if (running) return;
  running = true;
  try {
    if (!weather.isConfigured()) return;
    const [zones] = await pool.execute('SELECT id, name, latitude, longitude FROM parking_zones');
    const now = clock.now();
    for (const zone of zones) {
      try {
        const sent = await checkZone(zone, now);
        if (sent) console.log(`[weather] alerted ${sent} driver(s) at zone ${zone.id}`);
      } catch (err) {
        // One bad zone/API call must not stop the others
        console.error(`[weather] zone ${zone.id} failed:`, err.message);
      }
    }
  } finally {
    running = false;
  }
}

module.exports = { tick, isConfigured: weather.isConfigured };
