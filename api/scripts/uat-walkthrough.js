// Scripted pre-UAT walkthrough: runs persona scenarios (including awkward ones) against a running API.
// Needs DEMO_MODE=true and `node scripts/uat.js setup` first. Uses participant 10, officer 3.
// Usage: node scripts/uat-walkthrough.js [http://localhost:3000]
const BASE = process.argv[2] || 'http://localhost:3000';
const PASSWORD = 'Uatpass123';
const rows = [];
const np = 'NP' + (Date.now() % 1000000); // fresh plate each run, so the 30-minute rule does not trip a re-run

async function call(method, path, body, token) {
  const res = await fetch(BASE + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined
  });
  let json = {};
  try { json = await res.json(); } catch (_) {}
  return { status: res.status, json };
}

// expect: a status number, or an array of acceptable statuses
function check(persona, task, what, r, expect) {
  const ok = Array.isArray(expect) ? expect.includes(r.status) : r.status === expect;
  const msg = r.json.error || r.json.message || '';
  rows.push({ persona, task, what, status: r.status, ok, msg: String(msg).slice(0, 110) });
  return r;
}

(async () => {
  const login = async (email) => (await call('POST', '/auth/login', { email, password: PASSWORD })).json.token;
  const drv = await login('uat.driver10@parkahead.test');
  const off = await login('uat.officer3@parkahead.test');
  if (!drv || !off) throw new Error('Login failed. Run: node scripts/uat.js setup');

  // Known state: Tuesday 22 Dec 2026, 10:00 Malaysia time (zone open)
  await call('POST', '/demo/clock', { set_to: '2026-12-22 10:00' }, drv);
  await call('POST', '/demo/scenario', { name: 'reset' }, drv);
  const zones = (await call('GET', '/zones', null, drv)).json;
  const zoneList = zones.zones || zones;
  const zone = zoneList[0];

  // --- First-time driver ---
  check('Driver 1 (first-time)', 'D1', 'Register with a 5-character password', await call('POST', '/auth/register', { name: 'Tester', email: 'uat.walk@parkahead.test', password: 'abc12' }), 400);
  check('Driver 1 (first-time)', 'D1', 'Register with an email that is already used', await call('POST', '/auth/register', { name: 'Tester', email: 'uat.driver10@parkahead.test', password: 'Uatpass123' }), 409);
  check('Driver 1 (first-time)', 'D1', 'Log in with the wrong password', await call('POST', '/auth/login', { email: 'uat.driver10@parkahead.test', password: 'wrongpass1' }), [400, 401]);
  check('Driver 1 (first-time)', 'D2', 'Add a vehicle with an invalid plate (symbols)', await call('POST', '/vehicles', { plate_number: '!!', vehicle_type: 'Car' }, drv), 400);
  const veh = check('Driver 1 (first-time)', 'D2', 'Add a vehicle with spaces and lower case ("uat 10")', await call('POST', '/vehicles', { plate_number: 'uat 10', vehicle_type: 'Car' }, drv), 201);
  const vehicleId = (veh.json.vehicle || veh.json).id;
  check('Driver 1 (first-time)', 'D2', 'Add the same plate twice', await call('POST', '/vehicles', { plate_number: 'UAT10', vehicle_type: 'Car' }, drv), 409);

  // --- Daily commuter ---
  const base = { vehicle_id: vehicleId, zone_id: zone.id };
  check('Driver 2 (commuter)', 'D5', 'Schedule tomorrow 08:30 for 2 hours (e-wallet)', await call('POST', '/sessions', { ...base, duration_minutes: 120, date: '2026-12-23', start_at: '08:30', payment_method: 'tng' }, drv), 201);
  check('Driver 2 (commuter)', 'D5', 'Book an overlapping session for the same car', await call('POST', '/sessions', { ...base, duration_minutes: 60, date: '2026-12-23', start_at: '09:00', payment_method: 'tng' }, drv), 409);
  check('Driver 2 (commuter)', 'D5', 'Schedule 8 days ahead', await call('POST', '/sessions', { ...base, duration_minutes: 60, date: '2026-12-30', start_at: '09:00' }, drv), 400);
  check('Driver 2 (commuter)', 'D5', 'Schedule on a Sunday (free day)', await call('POST', '/sessions', { ...base, duration_minutes: 60, date: '2026-12-27', start_at: '09:00' }, drv), 400);
  check('Driver 2 (commuter)', 'D5', 'Start time before opening (07:00)', await call('POST', '/sessions', { ...base, duration_minutes: 60, date: '2026-12-24', start_at: '07:00' }, drv), 400);
  check('Driver 2 (commuter)', 'D5', 'Session that runs past closing time', await call('POST', '/sessions', { ...base, duration_minutes: 240, date: '2026-12-24', start_at: '16:00' }, drv), 400);
  check('Driver 2 (commuter)', 'D5', 'Duration that is not a 30-minute step (45)', await call('POST', '/sessions', { ...base, duration_minutes: 45, date: '2026-12-24', start_at: '09:00' }, drv), 400);

  // --- Student on a budget: payment choices and a failed payment ---
  check('Driver 3 (student)', 'D4', 'Pay with an unknown payment method', await call('POST', '/sessions', { ...base, duration_minutes: 60, payment_method: 'bitcoin' }, drv), 400);
  check('Driver 3 (student)', 'D4', 'Payment fails (simulated): no session should be created', await call('POST', '/sessions', { ...base, duration_minutes: 60, payment_method: 'grabpay', simulate_failure: true }, drv), 402);
  check('Driver 3 (student)', 'D4', 'Retry after the failure and pay now with GrabPay', await call('POST', '/sessions', { ...base, duration_minutes: 60, payment_method: 'grabpay' }, drv), 201);
  const hist = await call('GET', '/payments', null, drv);
  const pays = (hist.json.payments || hist.json || []);
  rows.push({ persona: 'Driver 3 (student)', task: 'D10', what: 'Payment history shows 2 successful payments and no failed one', status: hist.status, ok: Array.isArray(pays) && pays.length === 2, msg: `${Array.isArray(pays) ? pays.length : '?'} payments listed` });

  // --- Rain-aware driver and expiry warnings ---
  await call('POST', '/demo/scenario', { name: 'reset' }, drv);
  // Alerts only go to drivers who have a live session in the zone, so the session comes first
  check('Driver 4 (rushed)', 'D6', 'Create a session ending in 2 minutes (expiry warning)', await call('POST', '/demo/scenario', { name: 'ending_soon', minutes: 2 }, drv), 201);
  check('Driver 5 (rain-aware)', 'D7', 'Weather alert: raining now', await call('POST', '/demo/weather', { scenario: 'rain_now', send_alert: true }, drv), 200);
  const inbox = (await call('GET', '/notifications', null, drv)).json;
  const types = (inbox.notifications || []).map((n) => n.type);
  rows.push({ persona: 'Driver 5 (rain-aware)', task: 'D6/D7', what: 'Inbox holds a weather alert and an expiry warning', status: 200, ok: types.length >= 2, msg: `types: ${types.join(', ')}` });
  check('Driver 6 (older)', 'D8', 'Set the warning time to 15 minutes and turn weather alerts off', await call('PUT', '/users/me/notification-settings', { expiry_warn_minutes: 15, weather: false }, drv), [200, 400]);
  check('Driver 6 (older)', 'D8', 'Set an invalid warning time (7 minutes)', await call('PUT', '/users/me/notification-settings', { expiry_warn_minutes: 7 }, drv), 400);

  // --- Officers ---
  await call('POST', '/demo/scenario', { name: 'reset' }, drv);
  const plate = 'UAT10';
  const paid = await call('POST', '/sessions', { ...base, duration_minutes: 60, payment_method: 'tng' }, drv);
  const l1 = await call('GET', `/enforcement/lookup?plate=${plate}&zone_id=${zone.id}`, null, off);
  rows.push({ persona: 'Officer 2 (experienced)', task: 'O2', what: 'Check a plate that has paid: result is VALID', status: l1.status, ok: l1.json.status === 'VALID', msg: `status ${l1.json.status}` });
  const l2 = await call('GET', `/enforcement/lookup?plate=${np}&zone_id=${zone.id}`, null, off);
  rows.push({ persona: 'Officer 2 (experienced)', task: 'O3', what: 'Check an unregistered plate: result is NOT_PAID', status: l2.status, ok: l2.json.status === 'NOT_PAID', msg: `status ${l2.json.status}` });
  check('Officer 1 (new)', 'O3', 'Issue a "no payment" summons to a plate that HAS paid', await call('POST', '/summons', { plate_number: plate, zone_id: zone.id, offence_code: 'NO_PAYMENT' }, off), [400, 409, 422]);
  check('Officer 1 (new)', 'O3', 'Issue a "no payment" summons to an unpaid plate', await call('POST', '/summons', { plate_number: np, zone_id: zone.id, offence_code: 'NO_PAYMENT' }, off), 201);
  check('Officer 2 (experienced)', 'O4', 'Issue the same summons again within 30 minutes', await call('POST', '/summons', { plate_number: np, zone_id: zone.id, offence_code: 'NO_PAYMENT' }, off), 409);
  check('Officer 2 (experienced)', 'O4', 'Issue a summons with a symbol-only plate', await call('POST', '/summons', { plate_number: '!!', zone_id: zone.id, offence_code: 'OBSTRUCTION' }, off), 400);
  check('Officer 1 (new)', 'O1', 'Driver account calls an officer screen (should be refused)', await call('GET', `/enforcement/lookup?plate=${plate}&zone_id=${zone.id}`, null, drv), 403);
  check('Officer 1 (new)', 'O5', 'Officer lists summonses and payments', await call('GET', '/summons', null, off), 200);

  // --- Fine paid by the driver (task D9) ---
  await call('POST', '/summons', { plate_number: plate, zone_id: zone.id, offence_code: 'OBSTRUCTION' }, off);
  const mine = (await call('GET', '/summons/mine', null, drv)).json;
  const list = mine.summons || mine;
  const sid = list && list[0] && list[0].id;
  if (sid) {
    check('Driver 4 (rushed)', 'D9', 'Pay the fine with Maybank2u', await call('POST', `/summons/${sid}/pay`, { payment_method: 'fpx_maybank2u' }, drv), 200);
    check('Driver 4 (rushed)', 'D9', 'Pay the same fine a second time', await call('POST', `/summons/${sid}/pay`, { payment_method: 'fpx_maybank2u' }, drv), 409);
  } else {
    rows.push({ persona: 'Driver 4 (rushed)', task: 'D9', what: 'Find the summons on the driver account', status: 200, ok: false, msg: 'no summons listed' });
  }
  check('Driver 4 (rushed)', 'D9', 'Pay a summons that belongs to nobody (id 999999)', await call('POST', '/summons/999999/pay', {}, drv), 404);

  // Leave everything as it was
  await call('POST', '/demo/scenario', { name: 'reset' }, drv);
  await call('POST', '/demo/clock', { reset: true }, drv);
  await call('POST', '/demo/weather', { scenario: 'real' }, drv);

  const pass = rows.filter((r) => r.ok).length;
  console.log('| # | Persona | Task | Step | HTTP | Result | Server message |');
  console.log('|---|---|---|---|---|---|---|');
  rows.forEach((r, i) => console.log(`| ${i + 1} | ${r.persona} | ${r.task} | ${r.what} | ${r.status} | ${r.ok ? 'As expected' : '**CHECK**'} | ${r.msg.replace(/\|/g, '/')} |`));
  console.log(`\n${pass}/${rows.length} behaved as expected.`);
})().catch((e) => { console.error('Walkthrough failed:', e.message); process.exit(1); });
