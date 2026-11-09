const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const pool = require('./config/db');
const { apiLimiter } = require('./middleware/rateLimit');

const app = express();

// Behind a reverse proxy / host load balancer (needed for correct client IPs and rate limits).
// Set TRUST_PROXY=1 on the deployed server.
if (process.env.TRUST_PROXY) app.set('trust proxy', Number(process.env.TRUST_PROXY) || process.env.TRUST_PROXY);

app.disable('x-powered-by');
app.use(helmet());

// The mobile app is not a browser, so it does not need CORS. Only allow browsers
// from origins you list explicitly in CORS_ORIGINS (comma-separated).
const allowedOrigins = (process.env.CORS_ORIGINS || '')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);
app.use(cors({ origin: allowedOrigins.length ? allowedOrigins : false }));

app.use(express.json({ limit: '10kb' }));
app.use(apiLimiter);

// Health check: confirms the server and the database are both working
app.get('/health', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ok', database: 'connected' });
  } catch (err) {
    console.error(err);
    res.status(500).json({ status: 'error', database: 'unreachable' });
  }
});

app.use('/auth', require('./routes/auth'));
app.use('/vehicles', require('./routes/vehicles'));
app.use('/zones', require('./routes/zones'));
app.use('/sessions', require('./routes/sessions'));
app.use('/users', require('./routes/users'));
app.use('/notifications', require('./routes/notifications'));
app.use('/enforcement', require('./routes/enforcement'));
app.use('/summons', require('./routes/summons'));
app.use('/payments', require('./routes/payments'));
app.use('/weather', require('./routes/weather'));
app.use('/demo', require('./routes/demo')); // 404 unless the server runs with DEMO_MODE=true

// Unknown route
app.use((req, res) => res.status(404).json({ error: 'Not found' }));

// Central error handler
app.use((err, req, res, next) => {
  // Malformed JSON bodies and oversized payloads are the client's fault
  const status = err.status || err.statusCode || 500;
  if (status >= 500) console.error(err);
  res.status(status).json({
    error:
      status < 500 || err.expose
        ? err.type === 'entity.parse.failed'
          ? 'Invalid JSON body'
          : err.message
        : 'Internal server error'
  });
});

module.exports = app;
