const express = require('express');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const HttpError = require('../utils/httpError');
const { parseId } = require('../utils/params');

const router = express.Router();
router.use(auth);

// GET /notifications: my inbox, newest first
router.get('/', async (req, res, next) => {
  try {
    const [rows] = await pool.execute(
      `SELECT id, title, body, type, is_read, created_at
       FROM notifications WHERE user_id = ?
       ORDER BY created_at DESC, id DESC LIMIT 100`,
      [req.user.id]
    );
    const [counts] = await pool.execute(
      'SELECT COUNT(*) AS unread FROM notifications WHERE user_id = ? AND is_read = 0',
      [req.user.id]
    );
    res.json({
      notifications: rows.map((r) => ({ ...r, is_read: Boolean(r.is_read) })),
      unread_count: Number(counts[0].unread)
    });
  } catch (err) {
    next(err);
  }
});

// PATCH /notifications/:id/read
router.patch('/:id/read', async (req, res, next) => {
  try {
    const id = parseId(req.params.id);
    const [rows] = await pool.execute(
      'SELECT id FROM notifications WHERE id = ? AND user_id = ?',
      [id, req.user.id]
    );
    if (rows.length === 0) throw new HttpError(404, 'Notification not found');
    await pool.execute('UPDATE notifications SET is_read = 1 WHERE id = ?', [id]);
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

// POST /notifications/read-all
router.post('/read-all', async (req, res, next) => {
  try {
    await pool.execute('UPDATE notifications SET is_read = 1 WHERE user_id = ? AND is_read = 0', [
      req.user.id
    ]);
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

module.exports = router;