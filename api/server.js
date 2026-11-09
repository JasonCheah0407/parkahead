require('dotenv').config(); // must be the first line

const pool = require('./src/config/db');
const { assertSecrets } = require('./src/config/secrets');

assertSecrets(); // refuse to start with a missing or weak JWT secret

const app = require('./src/app');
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
