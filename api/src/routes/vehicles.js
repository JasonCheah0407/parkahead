const express = require('express');
const { z } = require('zod');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const requireRole = require('../middleware/role');
const validate = require('../middleware/validate');
const HttpError = require('../utils/httpError');
const { parseId } = require('../utils/params');
const COLORS = require('../config/vehicleColors');

const router = express.Router();
router.use(auth, requireRole('driver'));

// Plates are stored uppercase with no spaces, so the officer's lookup always matches
const vehicleSchema = z.object({
  plate_number: z
    .string()
    .trim()
    .transform((s) => s.toUpperCase().replace(/[\s-]+/g, ''))
    .refine((s) => /^[A-Z0-9]{2,10}$/.test(s), 'Enter a valid plate number'),
  vehicle_type: z.string().trim().max(30).optional(),
  color: z.enum(COLORS).optional() // label colour shown on the plate in the app
});

async function findOwnVehicle(id, userId) {
  const [rows] = await pool.execute(
    'SELECT id FROM vehicles WHERE id = ? AND user_id = ?',
    [id, userId]
  );
  if (rows.length === 0) throw new HttpError(404, 'Vehicle not found');
}

router.get('/', async (req, res, next) => {
  try {
    const [rows] = await pool.execute(
      'SELECT id, plate_number, vehicle_type, color, created_at FROM vehicles WHERE user_id = ? ORDER BY created_at DESC',
      [req.user.id]
    );
    res.json({ vehicles: rows });
  } catch (err) {
    next(err);
  }
});

router.post('/', validate(vehicleSchema), async (req, res, next) => {
  try {
    const { plate_number, vehicle_type, color } = req.body;
    const [result] = await pool.execute(
      'INSERT INTO vehicles (user_id, plate_number, vehicle_type, color) VALUES (?, ?, ?, ?)',
      [req.user.id, plate_number, vehicle_type || null, color || null]
    );
    res.status(201).json({
      vehicle: { id: result.insertId, plate_number, vehicle_type: vehicle_type || null, color: color || null }
    });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') {
      return next(new HttpError(409, 'That plate number is already registered'));
    }
    next(err);
  }
});

router.put('/:id', validate(vehicleSchema), async (req, res, next) => {
  try {
    const id = parseId(req.params.id);
    await findOwnVehicle(id, req.user.id);
    const { plate_number, vehicle_type, color } = req.body;
    await pool.execute(
      'UPDATE vehicles SET plate_number = ?, vehicle_type = ?, color = ? WHERE id = ? AND user_id = ?',
      [plate_number, vehicle_type || null, color || null, id, req.user.id]
    );
    res.json({ vehicle: { id, plate_number, vehicle_type: vehicle_type || null, color: color || null } });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') {
      return next(new HttpError(409, 'That plate number is already registered'));
    }
    next(err);
  }
});

router.delete('/:id', async (req, res, next) => {
  try {
    const id = parseId(req.params.id);
    await findOwnVehicle(id, req.user.id);

    const [open] = await pool.execute(
      "SELECT id FROM parking_sessions WHERE vehicle_id = ? AND status IN ('SCHEDULED','ACTIVE') LIMIT 1",
      [id]
    );
    if (open.length > 0) {
      throw new HttpError(409, 'This vehicle has a scheduled or active session');
    }

    await pool.execute('DELETE FROM vehicles WHERE id = ? AND user_id = ?', [id, req.user.id]);
    res.json({ message: 'Vehicle deleted' });
  } catch (err) {
    // Summons point at the vehicle, and the schema deliberately blocks deleting it
    if (err.code === 'ER_ROW_IS_REFERENCED_2') {
      return next(new HttpError(409, 'This vehicle has summons records and cannot be deleted'));
    }
    next(err);
  }
});

module.exports = router;