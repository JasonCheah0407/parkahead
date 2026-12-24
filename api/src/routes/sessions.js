const express = require('express');
const { z } = require('zod');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const requireRole = require('../middleware/role');
const validate = require('../middleware/validate');
const HttpError = require('../utils/httpError');
const clock = require('../utils/clock');
const { inMY, atMY, toSql } = require('../utils/time');
const paymentService = require('../services/paymentService');
const { CODES: PAYMENT_METHODS } = require('../config/paymentMethods');

const router = express.Router();
router.use(auth, requireRole('driver'));

// Assumptions: write these in your report
const { NO_CHARGE_DAYS } = require('../config/rules');
const MAX_ADVANCE_DAYS = 7;     // how far ahead a session can be scheduled
const STEP_MINUTES = 30;        // durations come in 30-minute steps
const MAX_DURATION = 630;       // 10.5 hours = full 08:00-18:30 window

const createSchema = z.object({
  vehicle_id: z.number().int().positive(),
  zone_id: z.number().int().positive(),
  duration_minutes: z
    .number()
    .int()
    .min(STEP_MINUTES)
    .max(MAX_DURATION)
    .refine((n) => n % STEP_MINUTES === 0, 'Duration must be in 30-minute steps'),
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Date must be YYYY-MM-DD').optional(),
  start_at: z .string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'Start time must be HH:mm (24-hour)').optional(),
  payment_method: z.enum(PAYMENT_METHODS).optional(), // how the driver chose to pay (simulated)
  simulate_failure: z.boolean().optional() // test the payment-failure path (ignored in production)
});

// POST /sessions: pay for a parking session, now or scheduled for later
router.post('/', validate(createSchema), async (req, res, next) => {
  const { vehicle_id, zone_id, duration_minutes, date, start_at, simulate_failure, payment_method } = req.body;
  const conn = await pool.getConnection();

  try {
    await conn.beginTransaction();

    // Locking the vehicle row stops two simultaneous requests creating overlapping sessions
    const [vehicles] = await conn.execute(
      'SELECT id FROM vehicles WHERE id = ? AND user_id = ? FOR UPDATE',
      [vehicle_id, req.user.id]
    );
    if (vehicles.length === 0) throw new HttpError(404, 'Vehicle not found');

    const [zones] = await conn.execute(
      'SELECT id, name, rate_per_hour, start_time, end_time FROM parking_zones WHERE id = ?',
      [zone_id]
    );
    if (zones.length === 0) throw new HttpError(404, 'Parking zone not found');
    const zone = zones[0];

    // ----- Work out the date, and when the session starts -----
    const nowMY = inMY(clock.now());
    const today = nowMY.format('YYYY-MM-DD');
    const dateStr = date || today;

    if (atMY(dateStr, '00:00:00').format('YYYY-MM-DD') !== dateStr) {
      throw new HttpError(400, 'That is not a valid date');
    }
    if (dateStr < today) throw new HttpError(400, 'Date cannot be in the past');
    if (dateStr > nowMY.add(MAX_ADVANCE_DAYS, 'day').format('YYYY-MM-DD')) {
      throw new HttpError(400, `You can schedule at most ${MAX_ADVANCE_DAYS} days ahead`);
    }
    if (NO_CHARGE_DAYS.includes(atMY(dateStr, '00:00:00').day())) {
      throw new HttpError(400, 'Parking is free on this day, so no payment is needed');
    }

    const open = atMY(dateStr, zone.start_time);
    const close = atMY(dateStr, zone.end_time);

        let start;
    if (start_at) {
      start = atMY(dateStr, `${start_at}:00`);
      if (start.isBefore(open)) {
        throw new HttpError(400, `Parking starts at ${zone.start_time.slice(0, 5)}`);
      }
      if (!start.isBefore(close)) {
        throw new HttpError(400, `That is after closing time (${zone.end_time.slice(0, 5)})`);
      }
      if (dateStr === today && !start.isAfter(nowMY)) {
        throw new HttpError(400, 'That start time has already passed');
      }
    } else if (dateStr === today) {
      // "Park now" only makes sense while parking is chargeable. Outside operating hours it is
      // free, so we do not quietly charge for the next opening: the driver must choose a start time.
      if (nowMY.isBefore(open) || !nowMY.isBefore(close)) {
        throw new HttpError(
          400,
          `Parking is free right now (operating hours are ${zone.start_time.slice(0, 5)} to ${zone.end_time.slice(0, 5)}), ` +
            'so no payment is needed. Choose a start time if you want to pay for a later session.'
        );
      }
      start = nowMY;
    } else {
      start = open;
    }

    // Starts in the future: SCHEDULED. Starts now: ACTIVE.
    const status = start.isAfter(nowMY) ? 'SCHEDULED' : 'ACTIVE';

    const end = start.add(duration_minutes, 'minute');
    if (end.isAfter(close)) {
      const maxMinutes = Math.floor(close.diff(start, 'minute') / STEP_MINUTES) * STEP_MINUTES;
      const closing = zone.end_time.slice(0, 5);
      throw new HttpError(
        400,
        maxMinutes < STEP_MINUTES
          ? `Too close to closing time (${closing}) to start a session`
          : `That would run past closing time (${closing}). The most you can book is ${maxMinutes} minutes.`
      );
    }

    // ----- Reject overlaps for the same vehicle -----
    const [overlaps] = await conn.execute(
      `SELECT id FROM parking_sessions
       WHERE vehicle_id = ? AND status IN ('SCHEDULED','ACTIVE')
         AND COALESCE(start_time, activation_at) < ?
         AND COALESCE(end_time, DATE_ADD(activation_at, INTERVAL duration_minutes MINUTE)) > ?
       LIMIT 1`,
      [vehicle_id, toSql(end), toSql(start)]
    );
    if (overlaps.length > 0) {
      throw new HttpError(409, 'This vehicle already has a session that overlaps that time');
    }

    // ----- Cost and (simulated) payment -----
    const amount = Math.round((Number(zone.rate_per_hour) * 100 * duration_minutes) / 60) / 100;
    const payment = await paymentService.charge({
      userId: req.user.id,
      amount,
      simulateFailure: simulate_failure === true
    });
    if (!payment.success) throw new HttpError(402, 'Payment failed. Please try again.');

    // ----- Save the session and payment -----
    const isActive = status === 'ACTIVE';
    const [ins] = await conn.execute(
      `INSERT INTO parking_sessions
         (vehicle_id, zone_id, activation_at, start_time, end_time, duration_minutes, status, amount)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        vehicle_id,
        zone_id,
        toSql(start),
        isActive ? toSql(start) : null,
        isActive ? toSql(end) : null,
        duration_minutes,
        status,
        amount
      ]
    );

    const paid = await paymentService.recordPayment(conn, {
      userId: req.user.id,
      type: 'SESSION',
      referenceId: ins.insertId,
      amount,
      method: payment_method || null
    });

    await conn.commit();

    res.status(201).json({
      session: {
        id: ins.insertId,
        vehicle_id,
        zone_id,
        zone_name: zone.name,
        status,
        activation_at: start.toDate(),
        start_time: isActive ? start.toDate() : null,
        end_time: isActive ? end.toDate() : null,
        duration_minutes,
        amount
      },
      payment: paid
    });
  } catch (err) {
    await conn.rollback().catch(() => {});
    next(err);
  } finally {
    conn.release();
  }
});

// GET /sessions: my sessions, newest first
router.get('/', async (req, res, next) => {
  try {
    const [rows] = await pool.execute(
      `SELECT s.id, s.vehicle_id, v.plate_number, v.color AS vehicle_color, s.zone_id, z.name AS zone_name,
              s.activation_at, s.start_time, s.end_time, s.duration_minutes,
              s.status, s.amount, s.created_at
       FROM parking_sessions s
       JOIN vehicles v ON v.id = s.vehicle_id
       JOIN parking_zones z ON z.id = s.zone_id
       WHERE v.user_id = ?
       ORDER BY s.activation_at DESC
       LIMIT 100`,
      [req.user.id]
    );
    res.json({ sessions: rows.map((r) => ({ ...r, amount: Number(r.amount) })) });
  } catch (err) {
    next(err);
  }
});

module.exports = router;