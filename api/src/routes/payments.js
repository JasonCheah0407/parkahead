const express = require('express');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const requireRole = require('../middleware/role');

const router = express.Router();
router.use(auth, requireRole('driver'));

// GET /payments: my payment history (parking and summonses), newest first
router.get('/', async (req, res, next) => {
  try {
    const [rows] = await pool.execute(
      `SELECT p.id, p.type, p.amount, p.status, p.paid_at, p.method, p.reference,
              COALESCE(vs.plate_number, sm.plate_number) AS plate_number,
              COALESCE(zs.name, zm.name) AS zone_name,
              sm.offence, s.duration_minutes,
              s.status AS session_status,
              COALESCE(vs.color, vm.color) AS vehicle_color,
              COALESCE(s.start_time, s.activation_at) AS session_start,
              COALESCE(s.end_time, DATE_ADD(s.activation_at, INTERVAL s.duration_minutes MINUTE)) AS session_end
       FROM payments p
       LEFT JOIN parking_sessions s ON p.type = 'SESSION' AND s.id = p.reference_id
       LEFT JOIN vehicles vs ON vs.id = s.vehicle_id
       LEFT JOIN parking_zones zs ON zs.id = s.zone_id
       LEFT JOIN summons sm ON p.type = 'SUMMONS' AND sm.id = p.reference_id
       LEFT JOIN vehicles vm ON vm.plate_number = sm.plate_number
       LEFT JOIN parking_zones zm ON zm.id = sm.zone_id
       WHERE p.user_id = ?
       ORDER BY p.paid_at DESC, p.id DESC
       LIMIT 100`,
      [req.user.id]
    );
    res.json({ payments: rows.map((r) => ({ ...r, amount: Number(r.amount) })) });
  } catch (err) {
    next(err);
  }
});

module.exports = router;