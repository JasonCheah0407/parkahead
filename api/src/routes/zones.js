const express = require('express');
const pool = require('../config/db');
const auth = require('../middleware/auth');

const router = express.Router();
router.use(auth);

// mysql2 returns DECIMAL columns as strings, so convert them to numbers for the app
const serialize = (z) => ({
  id: z.id,
  name: z.name,
  latitude: Number(z.latitude),
  longitude: Number(z.longitude),
  rate_per_hour: Number(z.rate_per_hour),
  start_time: z.start_time.slice(0, 5),
  end_time: z.end_time.slice(0, 5)
});

router.get('/', async (req, res, next) => {
  try {
    const [rows] = await pool.execute(
      'SELECT id, name, latitude, longitude, rate_per_hour, start_time, end_time FROM parking_zones ORDER BY name'
    );
    res.json({ zones: rows.map(serialize) });
  } catch (err) {
    next(err);
  }
});

module.exports = router;