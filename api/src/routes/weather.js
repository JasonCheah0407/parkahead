const express = require('express');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const requireRole = require('../middleware/role');
const HttpError = require('../utils/httpError');
const { parseId } = require('../utils/params');
const weather = require('../services/weatherService');

const router = express.Router();
router.use(auth, requireRole('driver', 'officer'));

// GET /weather?zone_id=1: current weather and the next few hours at a parking zone
// (drivers see their parking zone; officers see the zone they are patrolling)
router.get('/', async (req, res, next) => {
  try {
    if (!weather.isConfigured()) {
      throw new HttpError(503, 'Weather is not available right now', { expose: true });
    }
    const zoneId = parseId(req.query.zone_id);

    const [zones] = await pool.execute(
      'SELECT id, name, latitude, longitude FROM parking_zones WHERE id = ?',
      [zoneId]
    );
    if (zones.length === 0) throw new HttpError(404, 'Parking zone not found');
    const zone = zones[0];

    let data;
    try {
      data = await weather.zoneWeather({
        id: zone.id,
        latitude: Number(zone.latitude),
        longitude: Number(zone.longitude)
      });
    } catch (err) {
      console.error('[weather] lookup failed:', err.message);
      throw new HttpError(502, 'Weather is not available right now', { expose: true });
    }
    res.json({ zone: { id: zone.id, name: zone.name }, ...data });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
