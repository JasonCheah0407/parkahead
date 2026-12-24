// Simulated persona testing: each persona runs its task list against a running API, including the
// slips that persona typically makes. Records outcome, attempts, rejected attempts and response times.
// This is a simulation: it measures behaviour and speed, not how people feel about the screens.
// Needs DEMO_MODE=true and `node scripts/uat.js setup`. Usage: node scripts/uat-personas.js [baseUrl]
const BASE = process.argv[2] || 'http://localhost:3000';
const PW = 'Uatpass123';
const lat = []; // every call's duration in ms
const results = []; // one row per persona per task

async function call(method, path, body, token) {
  const t0 = process.hrtime.bigint();
  const res = await fetch(BASE + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined
  });
  let json = {};
  try { json = await res.json(); } catch (_) {}
  lat.push(Number(process.hrtime.bigint() - t0) / 1e6);
  return { status: res.status, json };
}
const ok = (r) => r.status >= 200 && r.status < 300;

// Runs the attempts for one task in order until one succeeds. attempts: [{label, fn}]
async function task(persona, id, name, attempts) {
  const t0 = Date.now();
  let rejected = 0, success = false, firstTry = false, msg = '';
  for (let i = 0; i < attempts.length; i++) {
    const r = await attempts[i]();
    if (ok(r)) { success = true; firstTry = i === 0; break; }
    rejected++;
    msg = r.json.details ? r.json.details.join('; ') : r.json.error || `HTTP ${r.status}`;
  }
  results.push({ persona, id, name, outcome: success ? (firstTry ? 'C' : 'H') : 'F', rejected, ms: Date.now() - t0, msg: rejected ? msg : '' });
}

(async () => {
  const login = async (e) => {
    const r = await call('POST', '/auth/login', { email: e, password: PW });
    if (!r.json.token) throw new Error(`login failed for ${e}`);
    return r.json.token;
  };
  const off = await login('uat.officer2@parkahead.test');
  const personas = [
    { id: 'D-P1 First-time driver', n: 1 }, { id: 'D-P2 Daily commuter', n: 2 }, { id: 'D-P3 Budget student', n: 3 },
    { id: 'D-P4 Rushed shopper', n: 4 }, { id: 'D-P5 Rain-aware driver', n: 5 }, { id: 'D-P6 Older driver', n: 6 }
  ];
  const tok = {};
  for (const p of personas) tok[p.n] = await login(`uat.driver${String(p.n).padStart(2, '0')}@parkahead.test`);

  const t0 = tok[1];
  await call('POST', '/demo/clock', { set_to: '2026-12-22 10:00' }, t0);
  const zones = (await call('GET', '/zones', null, t0)).json;
  const zone = (zones.zones || zones)[0];

  for (const p of personas) {
    const t = tok[p.n], plate = `UAT${String(p.n).padStart(2, '0')}`, name = p.id;
    await call('POST', '/demo/scenario', { name: 'reset' }, t);
    // clear vehicles from earlier runs via the API
    for (const v of ((await call('GET', '/vehicles', null, t)).json.vehicles || [])) await call('DELETE', `/vehicles/${v.id}`, null, t);
    let vid = null;
    const add = (pl) => async () => { const r = await call('POST', '/vehicles', { plate_number: pl, vehicle_type: 'Car' }, t); if (ok(r)) vid = (r.json.vehicle || r.json).id; return r; };
    const base = () => ({ vehicle_id: vid, zone_id: zone.id });
    const pay = (extra) => () => call('POST', '/sessions', { ...base(), ...extra }, t);

    const slipsPlate = p.n === 1 || p.n === 6; // typing a plate with symbols or spaces is the likely slip
    if ([1, 2, 6].includes(p.n)) await task(name, 'D2', 'Add vehicle', slipsPlate ? [add('UAT-' + '!'), add(plate.toLowerCase().replace('uat', 'uat '))] : [add(plate)]);
    else await call('POST', '/vehicles', { plate_number: plate, vehicle_type: 'Car' }, t).then((r) => { vid = (r.json.vehicle || r.json).id; });
    if (p.n === 1 || p.n === 3) await task(name, 'D3', 'Find zone and rate', [() => call('GET', '/zones', null, t)]);
    if ([1, 3, 6, 4, 5, 2].includes(p.n)) {
      if (p.n === 1) await task(name, 'D4', 'Pay and park now', [pay({ duration_minutes: 45, payment_method: 'tng' }), pay({ duration_minutes: 60, payment_method: 'tng' })]);
      else if (p.n === 3) await task(name, 'D4', 'Pay and park now', [pay({ duration_minutes: 60, payment_method: 'grabpay', simulate_failure: true }), pay({ duration_minutes: 60, payment_method: 'grabpay' })]);
      else if (p.n === 6) await task(name, 'D4', 'Pay and park now', [pay({ duration_minutes: 60, payment_method: 'fpx_maybank2u' })]);
      else if (p.n === 4 || p.n === 5) await task(name, 'D4', 'Pay and park now (setup for later tasks)', [pay({ duration_minutes: 60, payment_method: 'boost' })]);
    }
    if (p.n === 2) {
      await task(name, 'D5', 'Schedule tomorrow 09:00 for 2 h', [pay({ duration_minutes: 120, date: '2026-12-30', start_at: '09:00', payment_method: 'tng' }), pay({ duration_minutes: 120, date: '2026-12-23', start_at: '09:00', payment_method: 'tng' })]);
      await task(name, 'D10', 'Find earlier payment', [() => call('GET', '/payments', null, t)]);
    }
    if (p.n === 4 || p.n === 6) {
      await call('POST', '/demo/scenario', { name: 'reset' }, t);
      await call('POST', '/vehicles', { plate_number: plate, vehicle_type: 'Car' }, t).catch(() => {});
      await task(name, 'D6', 'Expiry warning arrives', [async () => { const r = await call('POST', '/demo/scenario', { name: 'ending_soon', minutes: 2 }, t); const n = (await call('GET', '/notifications', null, t)).json; return n.notifications && n.notifications.some((x) => x.type === 'session_expiring') ? { status: 200, json: {} } : { status: 500, json: { error: 'no expiry notification' } }; }]);
    }
    if (p.n === 5) {
      await task(name, 'D7', 'Weather alert arrives', [async () => { await call('POST', '/demo/weather', { scenario: 'rain_now', send_alert: true }, t); const n = (await call('GET', '/notifications', null, t)).json; return n.notifications && n.notifications.some((x) => x.type === 'weather_alert') ? { status: 200, json: {} } : { status: 500, json: { error: 'no weather notification' } }; }]);
    }
    if ([3, 5, 6].includes(p.n)) {
      const put = (b) => () => call('PUT', '/users/me/notification-settings', b, t);
      await task(name, 'D8', 'Change notification settings', p.n === 5 ? [put({ expiry_warn_minutes: 7 }), put({ expiry_warn_minutes: 15, weather: false })] : [put({ expiry_warn_minutes: 15, weather: false })]);
    }
    if (p.n === 4) {
      // an officer fines the plate, then the driver finds and pays it
      await call('POST', '/demo/scenario', { name: 'reset' }, t);
      await call('POST', '/summons', { plate_number: plate, zone_id: zone.id, offence_code: 'OBSTRUCTION' }, off);
      await task(name, 'D9', 'Find and pay a fine', [async () => {
        const m = (await call('GET', '/summons/mine', null, t)).json; const l = m.summons || m;
        return l && l[0] ? call('POST', `/summons/${l[0].id}/pay`, { payment_method: 'fpx_maybank2u' }, t) : { status: 404, json: { error: 'no summons shown' } };
      }]);
    }
  }

  // Officers
  const oname = ['O-P1 New officer', 'O-P2 Experienced officer'];
  const unpaid = 'UNP' + (Date.now() % 100000);
  const driverToken = tok[2];
  await call('POST', '/demo/scenario', { name: 'reset' }, driverToken);
  const dv = (await call('GET', '/vehicles', null, driverToken)).json.vehicles[0];
  await call('POST', '/sessions', { vehicle_id: dv.id, zone_id: zone.id, duration_minutes: 60, payment_method: 'tng' }, driverToken);
  const chk = (pl) => () => call('GET', `/enforcement/lookup?plate=${pl}&zone_id=${zone.id}`, null, off);
  const sum = (pl, code) => () => call('POST', '/summons', { plate_number: pl, zone_id: zone.id, offence_code: code }, off);
  await task(oname[0], 'O2', 'Check a paid plate', [chk('UAT02')]);
  // a new officer first tries to fine the plate that has paid (refused), then fines the unpaid one
  await task(oname[0], 'O3', 'Issue "no payment" summons', [sum('UAT02', 'NO_PAYMENT'), sum(unpaid, 'NO_PAYMENT')]);
  await task(oname[1], 'O2', 'Check a paid plate', [chk('UAT02')]);
  await task(oname[1], 'O3', 'Check unpaid plate, issue summons', [chk(unpaid), sum(unpaid + 'X', 'NO_PAYMENT')]);
  await task(oname[1], 'O4', 'Repeat summons within 30 min', [sum(unpaid + 'X', 'NO_PAYMENT')]);
  await task(oname[1], 'O5', 'Review summonses and payments', [() => call('GET', '/summons', null, off), () => call('GET', '/enforcement/payments?plate=UAT02', null, off)]);

  // Tidy up
  for (const p of personas) await call('POST', '/demo/scenario', { name: 'reset' }, tok[p.n]);
  await call('POST', '/demo/clock', { reset: true }, t0);
  await call('POST', '/demo/weather', { scenario: 'real' }, t0);

  const s = [...lat].sort((a, b) => a - b), q = (x) => s[Math.min(s.length - 1, Math.floor(x * s.length))].toFixed(0);
  console.log('| Persona | Task | Step | Outcome | Rejected attempts | Time (ms) | Message shown after a rejected attempt |');
  console.log('|---|---|---|---|---|---|---|');
  results.forEach((r) => console.log(`| ${r.persona} | ${r.id} | ${r.name} | ${r.outcome} | ${r.rejected} | ${r.ms} | ${r.msg.replace(/\|/g, '/')} |`));
  const c = (o) => results.filter((r) => r.outcome === o).length;
  console.log(`\nTasks: ${results.length}. Unaided (C): ${c('C')}. After a rejected attempt (H): ${c('H')}. Failed (F): ${c('F')}.`);
  console.log(`API calls: ${lat.length}. Response time ms: median ${q(0.5)}, p95 ${q(0.95)}, max ${s[s.length - 1].toFixed(0)}.`);
})().catch((e) => { console.error('Failed:', e.message); process.exit(1); });
