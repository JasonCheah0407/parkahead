const cron = require('node-cron');
const clock = require('../utils/clock');
const { toSql } = require('../utils/time');
const { activateDueSessions, expireDueSessions } = require('./sessionJobs');

let running = false;

async function tick() {
  if (running) return; // never let two runs overlap
  running = true;
  try {
    const nowSql = toSql(clock.now());

    // Activate first, then expire, so a session that is already past its
    // end time (e.g. server was down all day) goes straight to EXPIRED
    const activated = await activateDueSessions(nowSql);
    const expired = await expireDueSessions(nowSql);

    if (activated.length) console.log(`[jobs] activated sessions: ${activated.join(', ')}`);
    if (expired.length) console.log(`[jobs] expired sessions: ${expired.join(', ')}`);
  } catch (err) {
    console.error('[jobs] run failed:', err.message);
  } finally {
    running = false;
  }
}

function start() {
  tick(); // catch up immediately on startup (also handy for testing)
  cron.schedule('* * * * *', tick, { timezone: 'Asia/Kuala_Lumpur' });
  console.log('Session jobs scheduled (every minute)');
}

module.exports = { start, tick };