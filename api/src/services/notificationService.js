const pool = require('../config/db');
const { getMessaging } = require('../config/firebase');
const { TYPE_TO_COLUMN } = require('../config/notificationPrefs');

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

// Returns true if the notification was saved (and a push attempted),
// false if the driver has switched this type off (nothing is saved or sent).
async function send(userId, { title, body, type, data = {} }) {
  // One lookup for both the push token and the driver's notification choices
  let user = null;
  try {
    const cols = ['fcm_token', ...Object.values(TYPE_TO_COLUMN)].join(', ');
    const [rows] = await pool.execute(`SELECT ${cols} FROM users WHERE id = ?`, [userId]);
    user = rows[0] || null;
  } catch (err) {
    console.error('[notify] could not read user:', err.message);
  }

  const prefColumn = TYPE_TO_COLUMN[type];
  if (user && prefColumn && !user[prefColumn]) return false;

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
  const token = user && user.fcm_token;
  if (!messaging || !token) return true;

  try {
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
  return true;
}

module.exports = { send };
