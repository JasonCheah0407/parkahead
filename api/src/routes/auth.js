const express = require('express');
const bcrypt = require('bcrypt'); // use 'bcryptjs' if you installed that instead
const jwt = require('jsonwebtoken');
const { z } = require('zod');

const pool = require('../config/db');
const auth = require('../middleware/auth');
const validate = require('../middleware/validate');
const { loginLimiter, registerLimiter } = require('../middleware/rateLimit');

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
  return jwt.sign({ id: user.id, role: user.role }, process.env.JWT_SECRET, {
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
      'SELECT id, name, email, password_hash, role FROM users WHERE email = ?',
      [email]
    );
    const row = rows[0];

    // Same message for "no such user" and "wrong password" so attackers can't tell which
    const ok = await bcrypt.compare(password, row ? row.password_hash : DUMMY_HASH) && Boolean(row);
    if (!ok) {
      return res.status(401).json({ error: 'Invalid email or password' });
    }

    const user = { id: row.id, name: row.name, email: row.email, role: row.role };
    res.json({ token: signToken(user), user });
  } catch (err) {
    next(err);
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