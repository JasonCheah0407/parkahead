require('dotenv').config(); // must be the first line

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const pool = require('./src/config/db');

const app = express();

app.use(helmet());
app.use(cors());
app.use(express.json());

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

// Routes get added here in later steps, for example:
// app.use('/auth', require('./src/routes/auth'));

// Unknown route
app.use('/auth', require('./src/routes/auth'));
app.use('/vehicles', require('./src/routes/vehicles'));
app.use('/zones', require('./src/routes/zones'));
app.use('/sessions', require('./src/routes/sessions'));
app.use('/users', require('./src/routes/users'));
app.use('/notifications', require('./src/routes/notifications'));
app.use('/enforcement', require('./src/routes/enforcement'));
app.use('/summons', require('./src/routes/summons'));
app.use('/payments', require('./src/routes/payments'));

// Central error handler
app.use((err, req, res, next) => {
  console.error(err);
  const status = err.status || 500;
  res.status(status).json({
    error: status < 500 ? err.message : 'Internal server error'
  });
});

const port = process.env.PORT || 3000;

async function start() {
  try {
    await pool.query('SELECT 1');
    console.log('Database connected');
    require('./src/config/firebase').getMessaging(); // logs whether push is enabled
  } catch (err) {
    console.error('Database connection failed:', err.message);
    process.exit(1);
  }
  app.listen(port, () => {
    console.log(`API running on http://localhost:${port}`);
  });
  require('./src/jobs').start();
}

start();