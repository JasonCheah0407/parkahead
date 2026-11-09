const pool = require('../config/db');

async function details(ids) {
  if (ids.length === 0) return [];
  const [rows] = await pool.query(
    `SELECT s.id, s.end_time, z.name AS zone_name, v.user_id, v.plate_number
     FROM parking_sessions s
     JOIN vehicles v ON v.id = s.vehicle_id
     JOIN parking_zones z ON z.id = s.zone_id
     WHERE s.id IN (?)`,
    [ids]
  );
  return rows;
}

// Lock the matching rows, change them in one transaction, then return their details
async function transition(selectSql, selectParams, updateSql) {
  const conn = await pool.getConnection();
  let ids = [];
  try {
    await conn.beginTransaction();
    const [due] = await conn.execute(selectSql, selectParams);
    ids = due.map((r) => r.id);
    if (ids.length > 0) await conn.query(updateSql, [ids]);
    await conn.commit();
  } catch (err) {
    await conn.rollback().catch(() => {});
    throw err;
  } finally {
    conn.release();
  }
  return details(ids);
}

// SCHEDULED -> ACTIVE once the activation time has arrived
const activateDueSessions = (nowSql) =>
  transition(
    "SELECT id FROM parking_sessions WHERE status = 'SCHEDULED' AND activation_at <= ? FOR UPDATE",
    [nowSql],
    `UPDATE parking_sessions
     SET status = 'ACTIVE', start_time = activation_at,
         end_time = DATE_ADD(activation_at, INTERVAL duration_minutes MINUTE)
     WHERE id IN (?)`
  );

// ACTIVE sessions ending soon: flag them so the warning is only sent once.
// "Soon" is each driver's own choice (5, 10 or 15 minutes before the end).
const warnExpiringSessions = (nowSql) =>
  transition(
    `SELECT s.id FROM parking_sessions s
     JOIN vehicles v ON v.id = s.vehicle_id
     JOIN users u ON u.id = v.user_id
     WHERE s.status = 'ACTIVE' AND s.expiry_warned = 0 AND s.end_time > ?
       AND s.end_time <= DATE_ADD(?, INTERVAL u.expiry_warn_minutes MINUTE)
     FOR UPDATE OF s`,
    [nowSql, nowSql],
    'UPDATE parking_sessions SET expiry_warned = 1 WHERE id IN (?)'
  );

// ACTIVE -> EXPIRED once the end time has passed
const expireDueSessions = (nowSql) =>
  transition(
    "SELECT id FROM parking_sessions WHERE status = 'ACTIVE' AND end_time <= ? FOR UPDATE",
    [nowSql],
    "UPDATE parking_sessions SET status = 'EXPIRED' WHERE id IN (?)"
  );

module.exports = { activateDueSessions, warnExpiringSessions, expireDueSessions };