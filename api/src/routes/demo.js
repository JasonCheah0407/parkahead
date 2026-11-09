const express = require('express');
const dayjs = require('dayjs');
const { z } = require('zod');
const pool = require('../config/db');
const auth = require('../middleware/auth');
const requireRole = require('../middleware/role');
const validate = require('../middleware/validate');
const HttpError = require('../utils/httpError');
const clock = require('../utils/clock');
const demo = require('../utils/demoState');
const demoWeather = require('../services/demoWeather');
const weather = require('../services/weatherService');
const { atMY, toSql, inMY } = require('../utils/time');

const router = express.Router();

// Demo tools only exist when the server is started with DEMO_MODE=true.
// Otherwise every /demo route answers as if it were not there.
router.use((req, res, next) => {
  if (!demo.enabled()) return res.status(404).json({ error: 'Not found' });
  next();
});
router.use(auth);

const MAX_JUMP_MINUTES = 60 * 24 * 60; // 60 days either way

function stateBody() {
  return {
    enabled: true,
    offset_minutes: demo.offsetMinutes(),
    now: clock.now().toISOString(),
    real_now: dayjs().toISOString(),
    weather_scenario: demo.weatherScenario(),
    weather_scenarios: demoWeather.SCENARIOS
  };
}

// Run the background jobs now instead of waiting up to a minute for the schedule
async function runJobs() {
  const jobs = require('../jobs'); // loaded here to avoid a circular import at startup
  const weatherJob = require('../jobs/weatherJob');
  await jobs.tick();
  await weatherJob.tick();
}

// GET /demo/state
router.get('/state', (req, res) => res.json(stateBody()));

// POST /demo/clock: { reset: true } | { advance_minutes: 30 } | { set_to: "2026-11-09 08:55" } (Malaysia time)
const clockSchema = z
  .object({
    reset: z.literal(true).optional(),
    advance_minutes: z.number().int().min(-MAX_JUMP_MINUTES).max(MAX_JUMP_MINUTES).optional(),
    set_to: z
      .string()
      .regex(/^\d{4}-\d{2}-\d{2} ([01]\d|2[0-3]):[0-5]\d$/, 'Use YYYY-MM-DD HH:mm')
      .optional()
  })
  .refine((b) => [b.reset, b.advance_minutes, b.set_to].filter((v) => v !== undefined).length === 1, {
    message: 'Send exactly one of reset, advance_minutes or set_to'
  });

router.post('/clock', validate(clockSchema), async (req, res, next) => {
  try {
    const { reset, advance_minutes, set_to } = req.body;
    if (reset) {
      demo.setOffsetMinutes(0);
    } else if (advance_minutes !== undefined) {
      demo.setOffsetMinutes(demo.offsetMinutes() + advance_minutes);
    } else {
      const [date, time] = set_to.split(' ');
      const target = atMY(date, `${time}:00`);
      if (!target.isValid() || target.format('YYYY-MM-DD') !== date) throw new HttpError(400, 'That is not a valid date');
      const offset = target.diff(dayjs(), 'minute');
      if (Math.abs(offset) > MAX_JUMP_MINUTES) throw new HttpError(400, 'That is too far from today');
      demo.setOffsetMinutes(offset);
    }
    await runJobs(); // sessions start, warn and expire straight away
    res.json(stateBody());
  } catch (err) {
    next(err);
  }
});

// POST /demo/weather: { scenario: "rain_soon", send_alert: true }
const weatherSchema = z.object({
  scenario: z.string().refine((s) => s === 'real' || demoWeather.isScenario(s), 'Unknown weather scenario'),
  send_alert: z.boolean().optional()
});

router.post('/weather', validate(weatherSchema), async (req, res, next) => {
  try {
    const { scenario, send_alert } = req.body;
    demo.setWeatherScenario(scenario === 'real' ? null : scenario);
    weather.clearCache();
    if (send_alert) {
      // The normal "once per 3 hours" rule would block a repeat demo, so forget earlier alerts first
      await pool.query('DELETE FROM weather_alerts');
      await require('../jobs/weatherJob').tick();
    }
    res.json(stateBody());
  } catch (err) {
    next(err);
  }
});

// POST /demo/tick: run the background jobs now
router.post('/tick', async (req, res, next) => {
  try {
    await runJobs();
    res.json(stateBody());
  } catch (err) {
    next(err);
  }
});

// ----- Scenarios for the logged-in driver (their own account only) -----
const scenarioSchema = z.object({
  name: z.enum(['ending_soon', 'starting_soon', 'reset']),
  minutes: z.number().int().min(1).max(30).optional()
});

async function firstVehicle(userId) {
  const [rows] = await pool.execute('SELECT id, plate_number FROM vehicles WHERE user_id = ? ORDER BY id LIMIT 1', [userId]);
  return rows[0] || null;
}

router.post('/scenario', requireRole('driver'), validate(scenarioSchema), async (req, res, next) => {
  const conn = await pool.getConnection();
  try {
    const { name, minutes = 2 } = req.body;
    const userId = req.user.id;
    await conn.beginTransaction();

    if (name === 'reset') {
      // Clean slate for this driver: sessions, payments, summonses on their plates, notifications
      await conn.execute('DELETE FROM summons WHERE plate_number IN (SELECT plate_number FROM vehicles WHERE user_id = ?)', [userId]);
      await conn.execute('DELETE FROM payments WHERE user_id = ?', [userId]);
      await conn.execute('DELETE FROM parking_sessions WHERE vehicle_id IN (SELECT id FROM vehicles WHERE user_id = ?)', [userId]);
      await conn.execute('DELETE FROM notifications WHERE user_id = ?', [userId]);
      await conn.commit();
      return res.json({ ok: true, message: 'Your demo data was cleared.' });
    }

    const vehicle = await firstVehicle(userId);
    if (!vehicle) throw new HttpError(400, 'Add a vehicle first.');
    const [zones] = await conn.execute('SELECT id, name, rate_per_hour FROM parking_zones ORDER BY id LIMIT 1');
    if (zones.length === 0) throw new HttpError(400, 'There are no parking zones.');
    const zone = zones[0];

    // One live session per vehicle: do not stack a demo session on top of a real one
    const [busy] = await conn.execute(
      "SELECT id FROM parking_sessions WHERE vehicle_id = ? AND status IN ('SCHEDULED','ACTIVE') LIMIT 1",
      [vehicle.id]
    );
    if (busy.length > 0) throw new HttpError(409, 'This vehicle already has a session. Clear your demo data first.');

    const now = clock.now();
    const duration = 60;
    const amount = Math.round(Number(zone.rate_per_hour) * 100) / 100;
    let start, end, status;
    if (name === 'ending_soon') {
      end = now.add(minutes, 'minute');
      start = end.subtract(duration, 'minute');
      status = 'ACTIVE';
    } else {
      start = now.add(minutes, 'minute');
      end = start.add(duration, 'minute');
      status = 'SCHEDULED';
    }

    const [ins] = await conn.execute(
      `INSERT INTO parking_sessions
         (vehicle_id, zone_id, activation_at, start_time, end_time, duration_minutes, status, amount)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        vehicle.id,
        zone.id,
        toSql(start),
        status === 'ACTIVE' ? toSql(start) : null,
        status === 'ACTIVE' ? toSql(end) : null,
        duration,
        status,
        amount
      ]
    );
    await conn.execute(
      "INSERT INTO payments (user_id, type, reference_id, amount, status, paid_at) VALUES (?, 'SESSION', ?, ?, 'SUCCESS', ?)",
      [userId, ins.insertId, amount, toSql(now)]
    );
    await conn.commit();

    await runJobs(); // e.g. an "ending in 2 minutes" session gets its warning straight away
    res.status(201).json({
      ok: true,
      message:
        status === 'ACTIVE'
          ? `Session at ${zone.name} ends at ${inMY(end).format('h:mm A')}.`
          : `Session at ${zone.name} starts at ${inMY(start).format('h:mm A')}.`
    });
  } catch (err) {
    await conn.rollback().catch(() => {});
    next(err);
  } finally {
    conn.release();
  }
});

module.exports = router;
