const express = require('express');
const { z } = require('zod');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const validate = require('../middleware/validate');
const requireRole = require('../middleware/role');
const { SETTING_TO_COLUMN, WARN_MINUTE_CHOICES } = require('../config/notificationPrefs');

const router = express.Router();
router.use(auth);

const tokenSchema = z.object({ token: z.string().trim().min(20).max(512) });

// PUT /users/me/fcm-token: remember this phone for pushes
router.put('/me/fcm-token', validate(tokenSchema), async (req, res, next) => {
  try {
    const { token } = req.body;
    // If someone else was logged in on this phone before, they must stop receiving its pushes
    await pool.execute('UPDATE users SET fcm_token = NULL WHERE fcm_token = ? AND id <> ?', [
      token,
      req.user.id
    ]);
    await pool.execute('UPDATE users SET fcm_token = ? WHERE id = ?', [token, req.user.id]);
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

// ----- Notification choices (drivers) -----
const COLUMNS = Object.entries(SETTING_TO_COLUMN); // [apiName, column]

const prefsSchema = z.object({
  session_started: z.boolean().optional(),
  session_expiring: z.boolean().optional(),
  session_expired: z.boolean().optional(),
  summons: z.boolean().optional(),
  weather: z.boolean().optional(),
  expiry_warn_minutes: z
    .number()
    .refine((n) => WARN_MINUTE_CHOICES.includes(n), 'Warning time must be 5, 10 or 15 minutes')
    .optional()
});

async function readPrefs(userId) {
  const cols = COLUMNS.map(([, c]) => c).join(', ');
  const [rows] = await pool.execute(`SELECT ${cols}, expiry_warn_minutes FROM users WHERE id = ?`, [userId]);
  const row = rows[0];
  const out = {};
  for (const [name, col] of COLUMNS) out[name] = Boolean(row[col]);
  out.expiry_warn_minutes = Number(row.expiry_warn_minutes);
  return out;
}

// GET /users/me/notification-settings
router.get('/me/notification-settings', requireRole('driver'), async (req, res, next) => {
  try {
    res.json({ settings: await readPrefs(req.user.id) });
  } catch (err) {
    next(err);
  }
});

// PUT /users/me/notification-settings: send only the fields you want to change
router.put('/me/notification-settings', requireRole('driver'), validate(prefsSchema), async (req, res, next) => {
  try {
    const sets = [];
    const params = [];
    for (const [name, col] of COLUMNS) {
      if (typeof req.body[name] === 'boolean') {
        sets.push(`${col} = ?`);
        params.push(req.body[name] ? 1 : 0);
      }
    }
    if (req.body.expiry_warn_minutes !== undefined) {
      sets.push('expiry_warn_minutes = ?');
      params.push(req.body.expiry_warn_minutes);
    }
    if (sets.length > 0) {
      await pool.execute(`UPDATE users SET ${sets.join(', ')} WHERE id = ?`, [...params, req.user.id]);
    }
    res.json({ settings: await readPrefs(req.user.id) });
  } catch (err) {
    next(err);
  }
});

// DELETE /users/me/fcm-token: called on logout
router.delete('/me/fcm-token', async (req, res, next) => {
  try {
    await pool.execute('UPDATE users SET fcm_token = NULL WHERE id = ?', [req.user.id]);
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

module.exports = router;