const pool = require('../config/db');
const { getMessaging } = require('../config/firebase');

const CHANNEL_ID = 'parkahead_alerts'; // must match the channel created in the Flutter app
const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token'
]);

function toStringMap(obj) {
  const out = {};
  for (const [k, v] of Object.entries(obj)) {
    if (v !== null && v !== undefined) out[k] = String(v); // FCM data values must be strings
  }
  return out;
}

async function send(userId, { title, body, type, data = {} }) {
  let notificationId = null;

  try {
    const [ins] = await pool.execute(
      'INSERT INTO notifications (user_id, title, body, type) VALUES (?, ?, ?, ?)',
      [userId, title, body, type]
    );
    notificationId = ins.insertId;
  } catch (err) {
    console.error('[notify] could not save notification:', err.message);
  }

  const messaging = getMessaging();
  if (!messaging) return;

  let token = null;
  try {
    const [rows] = await pool.execute('SELECT fcm_token FROM users WHERE id = ?', [userId]);
    token = rows[0] && rows[0].fcm_token;
    if (!token) return;

    await messaging.send({
      token,
      notification: { title, body },
      data: toStringMap({ ...data, type, notificationId }),
      android: { priority: 'high', notification: { channelId: CHANNEL_ID } }
    });
  } catch (err) {
    if (DEAD_TOKEN_CODES.has(err.code)) {
      // Token is no longer valid (app uninstalled or data cleared): forget it
      await pool
        .execute('UPDATE users SET fcm_token = NULL WHERE id = ? AND fcm_token = ?', [userId, token])
        .catch(() => {});
    } else {
      console.error('[notify] push failed:', err.code || err.message);
    }
  }
}

module.exports = { send };