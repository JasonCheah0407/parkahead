const express = require('express');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const requireRole = require('../middleware/role');
const HttpError = require('../utils/httpError');
const { parseId } = require('../utils/params');
const { normalizePlate, isValidPlate } = require('../utils/plate');
const { assess } = require('../services/enforcementService');

const router = express.Router();
router.use(auth, requireRole('officer'));

// GET /enforcement/lookup?plate=ABC1234&zone_id=1
router.get('/lookup', async (req, res, next) => {
  try {
    const plate = normalizePlate(req.query.plate);
    if (!isValidPlate(plate)) throw new HttpError(400, 'Enter a valid plate number');
    const zoneId = parseId(req.query.zone_id);

    const [zones] = await pool.execute(
      'SELECT id, name, start_time, end_time FROM parking_zones WHERE id = ?',
      [zoneId]
    );
    if (zones.length === 0) throw new HttpError(404, 'Parking zone not found');
    const zone = zones[0];

    const a = await assess(pool, plate, zone);
    const [counts] = await pool.execute(
      "SELECT COUNT(*) AS n FROM summons WHERE plate_number = ? AND status = 'UNPAID'",
      [plate]
    );

    res.json({
      plate_number: plate,
      zone: {
        id: zone.id,
        name: zone.name,
        start_time: zone.start_time.slice(0, 5),
        end_time: zone.end_time.slice(0, 5)
      },
      registered: Boolean(a.vehicle),
      vehicle_type: a.vehicle ? a.vehicle.vehicle_type : null,
      charging_now: a.charging,
      status: a.status, // VALID | NOT_PAID | FREE_PERIOD
      active_session: a.validSession,
      upcoming_session: a.upcomingSession,
      last_expired_session: a.lastExpiredSession,
      unpaid_summons_count: Number(counts[0].n)
    });
  } catch (err) {
    next(err);
  }
});

// GET /enforcement/payments?plate=ABC1234  (plate is optional)
router.get('/payments', async (req, res, next) => {
  try {
    const params = [];
    let where = '';
    if (req.query.plate) {
      const plate = normalizePlate(req.query.plate);
      if (!isValidPlate(plate)) throw new HttpError(400, 'Enter a valid plate number');
      where = 'WHERE COALESCE(vs.plate_number, sm.plate_number) = ?';
      params.push(plate);
    }

    const [rows] = await pool.execute(
      `SELECT p.id, p.type, p.reference_id, p.amount, p.status, p.paid_at, p.method, p.reference,
              COALESCE(vs.plate_number, sm.plate_number) AS plate_number,
              u.name AS payer_name
       FROM payments p
       JOIN users u ON u.id = p.user_id
       LEFT JOIN parking_sessions s ON p.type = 'SESSION' AND s.id = p.reference_id
       LEFT JOIN vehicles vs ON vs.id = s.vehicle_id
       LEFT JOIN summons sm ON p.type = 'SUMMONS' AND sm.id = p.reference_id
       ${where}
       ORDER BY p.paid_at DESC, p.id DESC LIMIT 100`,
      params
    );
    res.json({ payments: rows.map((r) => ({ ...r, amount: Number(r.amount) })) });
  } catch (err) {
    next(err);
  }
});

module.exports = router;