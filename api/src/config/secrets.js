const WEAK = new Set(['change_me', 'secret', 'changeme', 'your_jwt_secret']);

// Fail fast instead of signing tokens with a guessable key
function assertSecrets(env = process.env) {
  const s = env.JWT_SECRET || '';
  if (!s) throw new Error('JWT_SECRET is not set');
  if (WEAK.has(s.toLowerCase()) || s.length < 32) {
    throw new Error('JWT_SECRET is too weak: use a random value of at least 32 characters');
  }
}

module.exports = { assertSecrets };
