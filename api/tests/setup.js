// Runs before every test file: load .env, then force test-safe settings
require('dotenv').config({ quiet: true });
process.env.NODE_ENV = 'test';
process.env.CLOCK_OFFSET_MINUTES = '0';
