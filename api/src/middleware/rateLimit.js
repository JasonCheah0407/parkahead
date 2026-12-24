const { rateLimit } = require('express-rate-limit');

const skip = () => process.env.NODE_ENV === 'test' && !process.env.TEST_RATE_LIMIT;

const make = (windowMinutes, limit, message) =>
  rateLimit({
    windowMs: windowMinutes * 60 * 1000,
    limit,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    skip,
    message: { error: message }
  });

// Everything: stops runaway clients and cheap scraping
const apiLimiter = make(15, 300, 'Too many requests. Please slow down.');
// Password guessing
const loginLimiter = make(15, 10, 'Too many login attempts. Try again in a few minutes.');
// Account spam
const registerLimiter = make(60, 10, 'Too many sign-ups from this network. Try again later.');

// Trying codes: with the per-code limit of 5 tries, this stops guessing across many requests
const resetLimiter = make(15, 10, 'Too many attempts. Try again in a few minutes.');

module.exports = { apiLimiter, loginLimiter, registerLimiter, resetLimiter };
