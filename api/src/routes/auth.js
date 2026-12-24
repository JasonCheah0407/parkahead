const express = require('express');
const bcrypt = require('bcrypt'); // use 'bcryptjs' if you installed that instead
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const { z } = require('zod');

const pool = require('../config/db');
const auth = require('../middleware/auth');
const validate = require('../middleware/validate');
const { loginLimiter, registerLimiter, resetLimiter } = require('../middleware/rateLimit');
const emailService = require('../services/emailService');

const router = express.Router();

const email = z
  .string()
  .trim()
  .email('Enter a valid email address')
  .transform((s) => s.toLowerCase());

const registerSchema = z.object({
  name: z.string().trim().min(2, 'Name must be at least 2 characters').max(100),
  email,
  password: z.string().min(8, 'Password must be at least 8 characters').max(72)
});

const loginSchema = z.object({
  email,
  password: z.string().min(1, 'Password is required')
});

function signToken(user) {
  return jwt.sign({ id: user.id, role: user.role, v: user.token_version || 0 }, process.env.JWT_SECRET, {
    algorithm: 'HS256',
    expiresIn: '7d'
  });
}

// Compared against when the email is unknown, so "no such user" takes as long as
// "wrong password" and response time does not reveal which emails are registered
const DUMMY_HASH = bcrypt.hashSync('not-a-real-password', 10);

// POST /auth/register  (drivers only; officers are created by seed script)
router.post('/register', registerLimiter, validate(registerSchema), async (req, res, next) => {
  try {
    const { name, email, password } = req.body;

    const [existing] = await pool.execute('SELECT id FROM users WHERE email = ?', [email]);
    if (existing.length > 0) {
      return res.status(409).json({ error: 'That email is already registered' });
    }

    const passwordHash = await bcrypt.hash(password, 10);
    const [result] = await pool.execute(
      'INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)',
      [name, email, passwordHash, 'driver']
    );

    const user = { id: result.insertId, name, email, role: 'driver' };
    res.status(201).json({ token: signToken(user), user });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') {
      return res.status(409).json({ error: 'That email is already registered' });
    }
    next(err);
  }
});

// POST /auth/login
router.post('/login', loginLimiter, validate(loginSchema), async (req, res, next) => {
  try {
    const { email, password } = req.body;

    const [rows] = await pool.execute(
      'SELECT id, name, email, password_hash, role, token_version FROM users WHERE email = ?',
      [email]
    );
    const row = rows[0];

    // Same message for "no such user" and "wrong password" so attackers can't tell which
    const ok = await bcrypt.compare(password, row ? row.password_hash : DUMMY_HASH) && Boolean(row);
    if (!ok) {
      return res.status(401).json({ error: 'Invalid email or password' });
    }

    const user = { id: row.id, name: row.name, email: row.email, role: row.role };
    res.json({ token: signToken({ ...user, token_version: row.token_version }), user });
  } catch (err) {
    next(err);
  }
});

// ---------- Forgot password ----------
const RESET_MINUTES = 15; // how long a code works
const RESET_MAX_TRIES = 5; // wrong guesses before the code is dead
const RESEND_SECONDS = 60; // no new code for the same account within this time

const forgotSchema = z.object({ email });

const resetSchema = z.object({
  email,
  code: z.string().trim().regex(/^\d{6}$/, 'Enter the 6-digit code'),
  new_password: z.string().min(8, 'Password must be at least 8 characters').max(72)
});

// Always the same answer, so nobody can use this to find out which emails have an account
const FORGOT_REPLY = { message: 'If that email is registered, we have sent a 6-digit code. It works for 15 minutes.' };
const BAD_CODE = { error: 'That code is not valid or has expired. Request a new one.' };

// POST /auth/forgot-password  { email }
router.post('/forgot-password', validate(forgotSchema), async (req, res, next) => {
  try {
    const { email } = req.body;
    const [rows] = await pool.execute('SELECT id, name, email FROM users WHERE email = ?', [email]);
    const user = rows[0];

    // Do the same work whether or not the account exists, so response time says nothing
    const code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
    const codeHash = await bcrypt.hash(code, 10);

    if (user) {
      const [recent] = await pool.execute(
        'SELECT id FROM password_resets WHERE user_id = ? AND created_at > DATE_SUB(UTC_TIMESTAMP(), INTERVAL ? SECOND) LIMIT 1',
        [user.id, RESEND_SECONDS]
      );
      if (recent.length === 0) {
        // Only the newest code works: cancel any earlier ones
        await pool.execute('UPDATE password_resets SET used_at = UTC_TIMESTAMP() WHERE user_id = ? AND used_at IS NULL', [user.id]);
        await pool.execute(
          'INSERT INTO password_resets (user_id, code_hash, expires_at, created_at) VALUES (?, ?, DATE_ADD(UTC_TIMESTAMP(), INTERVAL ? MINUTE), UTC_TIMESTAMP())',
          [user.id, codeHash, RESET_MINUTES]
        );
        // Not awaited: waiting for the mail server would show whether the account exists
        emailService.send({
          to: user.email,
          subject: 'Your ParkAhead password reset code',
          text:
            `Hi ${user.name},\n\nYour ParkAhead password reset code is ${code}.\n` +
            `It works for ${RESET_MINUTES} minutes and can be used once.\n\n` +
            'If you did not ask for this, you can ignore this email: your password has not changed.',
          demoNote: `reset code for ${user.email} is ${code}`
        });
      }
    }
    res.json(FORGOT_REPLY);
  } catch (err) {
    next(err);
  }
});

// POST /auth/reset-password  { email, code, new_password }
router.post('/reset-password', resetLimiter, validate(resetSchema), async (req, res, next) => {
  const conn = await pool.getConnection();
  try {
    const { email, code, new_password } = req.body;
    await conn.beginTransaction();

    const [users] = await conn.execute('SELECT id, email, name FROM users WHERE email = ? FOR UPDATE', [email]);
    const user = users[0];

    const [codes] = user
      ? await conn.execute(
          `SELECT id, code_hash, attempts FROM password_resets
           WHERE user_id = ? AND used_at IS NULL AND expires_at > UTC_TIMESTAMP()
           ORDER BY id DESC LIMIT 1 FOR UPDATE`,
          [user.id]
        )
      : [[]];
    const row = codes[0];

    // Compare even when nothing matched, so timing does not give the answer away
    const ok = await bcrypt.compare(code, row ? row.code_hash : DUMMY_HASH);
    if (!user || !row || !ok) {
      if (row) {
        const attempts = row.attempts + 1;
        // Too many wrong guesses: the code is dead and a new one must be requested
        await conn.execute(
          'UPDATE password_resets SET attempts = ?, used_at = IF(? >= ?, UTC_TIMESTAMP(), used_at) WHERE id = ?',
          [attempts, attempts, RESET_MAX_TRIES, row.id]
        );
      }
      await conn.commit();
      return res.status(400).json(BAD_CODE);
    }

    const passwordHash = await bcrypt.hash(new_password, 10);
    // New password, every earlier login invalidated, this code (and any others) spent
    await conn.execute('UPDATE users SET password_hash = ?, token_version = token_version + 1 WHERE id = ?', [passwordHash, user.id]);
    await conn.execute('UPDATE password_resets SET used_at = UTC_TIMESTAMP() WHERE user_id = ? AND used_at IS NULL', [user.id]);
    await conn.commit();

    emailService.send({
      to: user.email,
      subject: 'Your ParkAhead password was changed',
      text: `Hi ${user.name},\n\nYour ParkAhead password was just changed. If this was not you, ask for a new reset code right away.`
    });
    res.json({ message: 'Password changed. Please log in with your new password.' });
  } catch (err) {
    await conn.rollback().catch(() => {});
    next(err);
  } finally {
    conn.release();
  }
});

// GET /auth/me  (requires a valid token)
router.get('/me', auth, async (req, res, next) => {
  try {
    const [rows] = await pool.execute(
      'SELECT id, name, email, role FROM users WHERE id = ?',
      [req.user.id]
    );
    if (rows.length === 0) {
      return res.status(404).json({ error: 'User not found' });
    }
    res.json({ user: rows[0] });
  } catch (err) {
    next(err);
  }
});

module.exports = router;