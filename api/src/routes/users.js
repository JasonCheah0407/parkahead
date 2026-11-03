const express = require('express');
const { z } = require('zod');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const validate = require('../middleware/validate');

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