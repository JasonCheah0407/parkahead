const jwt = require('jsonwebtoken');
const pool = require('../config/db');

module.exports = async (req, res, next) => {
  const header = req.headers.authorization || '';
  const [scheme, token] = header.split(' ');

  if (scheme !== 'Bearer' || !token) {
    return res.status(401).json({ error: 'Missing or invalid token' });
  }

  let payload;
  try {
    payload = jwt.verify(token, process.env.JWT_SECRET, { algorithms: ['HS256'] });
  } catch (err) {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }

  try {
    // The account is the source of truth: it must still exist, and a password reset
    // (which raises token_version) logs the account out everywhere. Tokens issued before
    // token versions existed carry no "v" and count as version 0.
    const [rows] = await pool.execute('SELECT role, token_version FROM users WHERE id = ?', [payload.id]);
    const user = rows[0];
    if (!user || user.token_version !== (payload.v ?? 0)) {
      return res.status(401).json({ error: 'Invalid or expired token' });
    }
    req.user = { id: payload.id, role: user.role }; // role from the database, not from the token
    next();
  } catch (err) {
    next(err);
  }
};
