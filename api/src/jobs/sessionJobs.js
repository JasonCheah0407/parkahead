const pool = require('../config/db');

/**
 * SCHEDULED -> ACTIVE once activation time has arrived.
 * start_time uses the planned activation time, so a session always ends when it
 * was meant to, even if the server was briefly down at 08:00.
 * Returns the ids it changed (Week 4 uses these to send notifications).
 */
async function activateDueSessions(nowSql) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    const [due] = await conn.execute(
      "SELECT id FROM parking_sessions WHERE status = 'SCHEDULED' AND activation_at <= ? FOR UPDATE",
      [nowSql]
    );

    const ids = due.map((r) => r.id);
    if (ids.length > 0) {
      await conn.query(
        `UPDATE parking_sessions
         SET status = 'ACTIVE',
             start_time = activation_at,
             end_time = DATE_ADD(activation_at, INTERVAL duration_minutes MINUTE)
         WHERE id IN (?)`,
        [ids]
      );
    }

    await conn.commit();
    return ids;
  } catch (err) {
    await conn.rollback().catch(() => {});
    throw err;
  } finally {
    conn.release();
  }
}

/** ACTIVE -> EXPIRED once end_time has passed. */
async function expireDueSessions(nowSql) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    const [due] = await conn.execute(
      "SELECT id FROM parking_sessions WHERE status = 'ACTIVE' AND end_time <= ? FOR UPDATE",
      [nowSql]
    );

    const ids = due.map((r) => r.id);
    if (ids.length > 0) {
      await conn.query("UPDATE parking_sessions SET status = 'EXPIRED' WHERE id IN (?)", [ids]);
    }

    await conn.commit();
    return ids;
  } catch (err) {
    await conn.rollback().catch(() => {});
    throw err;
  } finally {
    conn.release();
  }
}

module.exports = { activateDueSessions, expireDueSessions };