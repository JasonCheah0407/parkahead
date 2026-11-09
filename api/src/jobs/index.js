const cron = require('node-cron');
const dayjs = require('dayjs');
const clock = require('../utils/clock');
const { toSql, inMY } = require('../utils/time');
const notifications = require('../services/notificationService');
const { activateDueSessions, warnExpiringSessions, expireDueSessions } = require('./sessionJobs');

const weatherJob = require('./weatherJob');

let running = false;

const hm = (d) => inMY(d).format('h:mm A');
const who = (s) => `${s.zone_name} (${s.plate_number})`;

async function notifyAll(rows, build) {
  await Promise.all(rows.map((s) => notifications.send(s.user_id, build(s))));
}

async function tick() {
  if (running) return; // never let two runs overlap
  running = true;
  try {
    const now = clock.now();
    const nowSql = toSql(now);

    const activated = await activateDueSessions(nowSql);
    const warned = await warnExpiringSessions(nowSql);
    const expired = await expireDueSessions(nowSql);

    // If a session was already over when we got to it (server was down), skip
    // "started": the "expired" message covers it
    const startedNow = activated.filter((s) => dayjs(s.end_time).isAfter(now));

    await notifyAll(startedNow, (s) => ({
      type: 'session_started',
      title: 'Parking started',
      body: `Your session at ${who(s)} is now active until ${hm(s.end_time)}.`,
      data: { sessionId: s.id }
    }));

    await notifyAll(warned, (s) => {
      const mins = Math.max(1, Math.ceil(dayjs(s.end_time).diff(now, 'minute', true)));
      return {
        type: 'session_expiring',
        title: 'Parking ending soon',
        body: `Your session at ${who(s)} ends in ${mins} min (at ${hm(s.end_time)}).`,
        data: { sessionId: s.id }
      };
    });

    await notifyAll(expired, (s) => ({
      type: 'session_expired',
      title: 'Parking expired',
      body: `Your session at ${who(s)} has ended. Start a new session or move your vehicle to avoid a summons.`,
      data: { sessionId: s.id }
    }));

    if (activated.length) console.log(`[jobs] activated: ${activated.map((s) => s.id).join(', ')}`);
    if (warned.length) console.log(`[jobs] expiry warning: ${warned.map((s) => s.id).join(', ')}`);
    if (expired.length) console.log(`[jobs] expired: ${expired.map((s) => s.id).join(', ')}`);
  } catch (err) {
    console.error('[jobs] run failed:', err.message);
  } finally {
    running = false;
  }
}

function start() {
  tick(); // catch up straight away on startup (also handy for testing)
  cron.schedule('* * * * *', tick, { timezone: 'Asia/Kuala_Lumpur' });
  console.log('Session jobs scheduled (every minute)');

  // In demo mode the weather can be faked, so the job runs even without an API key
  if (weatherJob.isConfigured() || process.env.DEMO_MODE === 'true') {
    weatherJob.tick();
    cron.schedule('*/10 * * * *', weatherJob.tick, { timezone: 'Asia/Kuala_Lumpur' });
    console.log('Weather alert job scheduled (every 10 minutes)');
  } else {
    console.log('Weather alerts disabled: set OPENWEATHER_API_KEY to enable');
  }
}

module.exports = { start, tick };