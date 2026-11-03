const dayjs = require('dayjs');
const clock = require('../utils/clock');
const { inMY, atMY, toSql } = require('../utils/time');
const { NO_CHARGE_DAYS } = require('../config/rules');

const endOf = (s) =>
  s.end_time ? dayjs(s.end_time) : dayjs(s.activation_at).add(s.duration_minutes, 'minute');

const info = (s) =>
  s
    ? { id: s.id, status: s.status, starts_at: s.start_time || s.activation_at, ends_at: endOf(s).toDate() }
    : null;

const COLS = 's.id, s.status, s.activation_at, s.start_time, s.end_time, s.duration_minutes';
const FROM =
  'FROM parking_sessions s JOIN vehicles v ON v.id = s.vehicle_id WHERE v.plate_number = ? AND s.zone_id = ?';

/** `db` can be the pool or a connection. `zone` needs id, start_time, end_time. */
async function assess(db, plate, zone) {
  const now = clock.now();
  const nowMY = inMY(now);
  const today = nowMY.format('YYYY-MM-DD');
  const open = atMY(today, zone.start_time);
  const close = atMY(today, zone.end_time);

  // Is parking chargeable in this zone right now?
  const charging =
    !NO_CHARGE_DAYS.includes(nowMY.day()) && !nowMY.isBefore(open) && nowMY.isBefore(close);

  const nowSql = toSql(now);

  const [vehicles] = await db.execute(
    'SELECT id, user_id, vehicle_type FROM vehicles WHERE plate_number = ?',
    [plate]
  );
  const vehicle = vehicles[0] || null;

  // Valid now: ACTIVE and not past its end, OR scheduled and due but not yet flipped
  // by the cron job (so up-to-a-minute lag never unfairly marks a driver as unpaid)
  const [valid] = await db.execute(
    `SELECT ${COLS} ${FROM}
       AND ((s.status = 'ACTIVE' AND s.end_time > ?)
         OR (s.status = 'SCHEDULED' AND s.activation_at <= ?
             AND DATE_ADD(s.activation_at, INTERVAL s.duration_minutes MINUTE) > ?))
     ORDER BY s.activation_at DESC LIMIT 1`,
    [plate, zone.id, nowSql, nowSql, nowSql]
  );

  const [upcoming] = await db.execute(
    `SELECT ${COLS} ${FROM} AND s.status = 'SCHEDULED' AND s.activation_at > ?
     ORDER BY s.activation_at ASC LIMIT 1`,
    [plate, zone.id, nowSql]
  );

  const [expired] = await db.execute(
    `SELECT ${COLS} ${FROM} AND s.status = 'EXPIRED' ORDER BY s.end_time DESC LIMIT 1`,
    [plate, zone.id]
  );

  const validSession = info(valid[0]);
  return {
    vehicle,
    charging,
    validSession,
    upcomingSession: info(upcoming[0]),
    lastExpiredSession: info(expired[0]),
    status: validSession ? 'VALID' : charging ? 'NOT_PAID' : 'FREE_PERIOD'
  };
}

module.exports = { assess };