const express = require('express');
const { z } = require('zod');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const requireRole = require('../middleware/role');
const validate = require('../middleware/validate');
const HttpError = require('../utils/httpError');
const clock = require('../utils/clock');
const { toSql } = require('../utils/time');
const { normalizePlate, isValidPlate } = require('../utils/plate');
const { OFFENCES, DUPLICATE_SUMMONS_MINUTES } = require('../config/rules');
const { assess } = require('../services/enforcementService');
const notifications = require('../services/notificationService');
const { parseId } = require('../utils/params');
const paymentService = require('../services/paymentService');
const { CODES: PAYMENT_METHODS } = require('../config/paymentMethods');

const router = express.Router();
router.use(auth);

const createSchema = z.object({
  plate_number: z
    .string()
    .trim()
    .transform((s) => normalizePlate(s))
    .refine((s) => isValidPlate(s), 'Enter a valid plate number'),
  zone_id: z.number().int().positive(),
  offence_code: z.enum(Object.keys(OFFENCES))
});

// GET /summons/offences: offence list for the officer's dropdown
router.get('/offences', requireRole('officer'), (req, res) => {
  res.json({
    offences: Object.entries(OFFENCES).map(([code, o]) => ({
      code,
      label: o.label,
      fine: o.fine,
      requires_no_payment: o.requiresNoPayment
    }))
  });
});

// POST /summons: issue a summons. The fine comes from the server, never from the app.
router.post('/', requireRole('officer'), validate(createSchema), async (req, res, next) => {
  try {
    const { plate_number, zone_id, offence_code } = req.body;
    const offence = OFFENCES[offence_code];

    const [zones] = await pool.execute(
      'SELECT id, name, start_time, end_time FROM parking_zones WHERE id = ?',
      [zone_id]
    );
    if (zones.length === 0) throw new HttpError(404, 'Parking zone not found');
    const zone = zones[0];

    const a = await assess(pool, plate_number, zone);

    if (offence.requiresNoPayment) {
      if (!a.charging) {
        throw new HttpError(
          400,
          'Parking is not chargeable in this zone right now, so this summons cannot be issued'
        );
      }
      if (a.validSession) {
        throw new HttpError(409, 'This vehicle has a valid parking session in this zone');
      }
    }

    // Guard against double-taps and two officers issuing the same summons
    const since = toSql(clock.now().subtract(DUPLICATE_SUMMONS_MINUTES, 'minute'));
    const [dups] = await pool.execute(
      `SELECT id FROM summons
       WHERE plate_number = ? AND zone_id = ? AND offence = ? AND issued_at > ? LIMIT 1`,
      [plate_number, zone_id, offence.label, since]
    );
    if (dups.length > 0) {
      throw new HttpError(
        409,
        `A summons for this offence was already issued to this plate in the last ${DUPLICATE_SUMMONS_MINUTES} minutes`
      );
    }

    const issuedAt = clock.now();
    const [ins] = await pool.execute(
      `INSERT INTO summons
         (vehicle_id, session_id, officer_id, zone_id, plate_number, offence, fine_amount, status, issued_at)
       VALUES (?, NULL, ?, ?, ?, ?, ?, 'UNPAID', ?)`,
      [
        a.vehicle ? a.vehicle.id : null,
        req.user.id,
        zone_id,
        plate_number,
        offence.label,
        offence.fine,
        toSql(issuedAt)
      ]
    );

    // Tell the owner if this plate belongs to a registered driver (and they have not
    // switched summons notifications off)
    let notified = false;
    if (a.vehicle) {
      notified = await notifications.send(a.vehicle.user_id, {
        type: 'summons',
        title: 'Summons issued',
        body: `A summons of RM ${offence.fine.toFixed(2)} was issued to ${plate_number} at ${zone.name}: ${offence.label}. Pay it in the app.`,
        data: { summonsId: ins.insertId }
      });
    }

    res.status(201).json({
      summons: {
        id: ins.insertId,
        plate_number,
        zone_name: zone.name,
        offence: offence.label,
        fine_amount: offence.fine,
        status: 'UNPAID',
        issued_at: issuedAt.toDate()
      },
      driver_notified: notified
    });
  } catch (err) {
    next(err);
  }
});

// GET /summons?status=UNPAID&plate=ABC1234: summons history (both filters optional)
router.get('/', requireRole('officer'), async (req, res, next) => {
  try {
    const conditions = [];
    const params = [];

    // ?mine=true: only the summonses this officer issued (for the officer's home page)
    if (req.query.mine === 'true') {
      conditions.push('sm.officer_id = ?');
      params.push(req.user.id);
    }
    if (req.query.status) {
      if (!['UNPAID', 'PAID'].includes(req.query.status)) {
        throw new HttpError(400, 'Status must be UNPAID or PAID');
      }
      conditions.push('sm.status = ?');
      params.push(req.query.status);
    }
    if (req.query.plate) {
      const plate = normalizePlate(req.query.plate);
      if (!isValidPlate(plate)) throw new HttpError(400, 'Enter a valid plate number');
      conditions.push('sm.plate_number = ?');
      params.push(plate);
    }

    const where = conditions.length ? `WHERE ${conditions.join(' AND ')}` : '';
    const [rows] = await pool.execute(
      `SELECT sm.id, sm.plate_number, sm.offence, sm.fine_amount, sm.status,
              sm.issued_at, sm.paid_at, z.name AS zone_name, u.name AS officer_name
       FROM summons sm
       JOIN parking_zones z ON z.id = sm.zone_id
       JOIN users u ON u.id = sm.officer_id
       ${where}
       ORDER BY sm.issued_at DESC, sm.id DESC LIMIT 100`,
      params
    );
    res.json({ summons: rows.map((r) => ({ ...r, fine_amount: Number(r.fine_amount) })) });
  } catch (err) {
    next(err);
  }
});

// GET /summons/mine: summonses issued to plates registered to me
router.get('/mine', requireRole('driver'), async (req, res, next) => {
  try {
    const [rows] = await pool.execute(
      `SELECT sm.id, sm.plate_number, sm.offence, sm.fine_amount, sm.status,
              sm.issued_at, sm.paid_at, z.name AS zone_name, u.name AS officer_name
       FROM summons sm
       JOIN parking_zones z ON z.id = sm.zone_id
       JOIN users u ON u.id = sm.officer_id
       WHERE sm.plate_number IN (SELECT plate_number FROM vehicles WHERE user_id = ?)
       ORDER BY (sm.status = 'UNPAID') DESC, sm.issued_at DESC, sm.id DESC
       LIMIT 100`,
      [req.user.id]
    );
    res.json({
      summons: rows.map((r) => ({ ...r, fine_amount: Number(r.fine_amount) })),
      unpaid_count: rows.filter((r) => r.status === 'UNPAID').length
    });
  } catch (err) {
    next(err);
  }
});

// POST /summons/:id/pay: pay one of my summonses (simulated payment)
router.post('/:id/pay', requireRole('driver'), async (req, res, next) => {
  const conn = await pool.getConnection();
  try {
    const id = parseId(req.params.id);
    const simulateFailure = !!req.body && req.body.simulate_failure === true;
    const method = req.body && req.body.payment_method;
    if (method !== undefined && !PAYMENT_METHODS.includes(method)) {
      throw new HttpError(400, 'Choose one of the listed payment methods');
    }

    await conn.beginTransaction();

    // Only summonses issued to a plate that is registered to this driver
    const [own] = await conn.execute(
      `SELECT sm.id FROM summons sm
       JOIN vehicles v ON v.plate_number = sm.plate_number
       WHERE sm.id = ? AND v.user_id = ?`,
      [id, req.user.id]
    );
    if (own.length === 0) throw new HttpError(404, 'Summons not found');

    // Lock the row so a double-tap or two phones cannot pay it twice
    const [rows] = await conn.execute(
      'SELECT status, fine_amount FROM summons WHERE id = ? FOR UPDATE',
      [id]
    );
    if (rows[0].status === 'PAID') {
      throw new HttpError(409, 'This summons has already been paid');
    }

    const amount = Number(rows[0].fine_amount);
    const payment = await paymentService.charge({
      userId: req.user.id,
      amount,
      simulateFailure
    });
    if (!payment.success) throw new HttpError(402, 'Payment failed. Please try again.');

    const paidAt = clock.now();
    const paidSql = toSql(paidAt);
    await conn.execute("UPDATE summons SET status = 'PAID', paid_at = ? WHERE id = ?", [
      paidSql,
      id
    ]);
    const paid = await paymentService.recordPayment(conn, {
      userId: req.user.id,
      type: 'SUMMONS',
      referenceId: id,
      amount,
      method: method || null,
      paidAtSql: paidSql
    });

    await conn.commit();
    res.json({
      summons: { id, status: 'PAID', fine_amount: amount, paid_at: paidAt.toDate() },
      payment: paid
    });
  } catch (err) {
    await conn.rollback().catch(() => {});
    next(err);
  } finally {
    conn.release();
  }
});
module.exports = router;