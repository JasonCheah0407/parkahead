// Runs before every test file: load .env, then force test-safe settings
require('dotenv').config({ quiet: true });
process.env.NODE_ENV = 'test';
process.env.CLOCK_OFFSET_MINUTES = '0';
// Demo mode (switched on in .env for presentations) would take over the clock; tests that need it set it themselves
process.env.DEMO_MODE = 'false';
