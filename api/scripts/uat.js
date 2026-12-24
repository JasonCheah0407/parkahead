// UAT helper for facilitators.
//
//   node scripts/uat.js setup        create the test accounts (safe to run again)
//   node scripts/uat.js reset 3      clear participant 3's sessions, payments, summonses, notifications
//   node scripts/uat.js reset all    same for every participant
//   node scripts/uat.js summons 3    issue one unpaid summons to participant 3's car (for task D9)
//   node scripts/uat.js remove       delete every UAT account and all of its data
//
// Needs the database from api/.env. Does not call the API, so it is not rate limited.
// Participant accounts: uat.driver01@parkahead.test ... uat.driver10@parkahead.test
// Officer accounts:     uat.officer1@parkahead.test ... uat.officer3@parkahead.test
require('dotenv').config({ path: require('path').join(__dirname, '..', '.env') });
const bcrypt = require('bcrypt');
const pool = require('../src/config/db');

const PASSWORD = 'Uatpass123'; // test accounts only
const DRIVERS = 10;
const OFFICERS = 3;
const pad = (n) => String(n).padStart(2, '0');
const driverEmail = (n) => `uat.driver${pad(n)}@parkahead.test`;
const officerEmail = (n) => `uat.officer${n}@parkahead.test`;
const plateOf = (n) => `UAT${pad(n)}`;

async function ensureUser(name, email, role, hash) {
  const [rows] = await pool.execute('SELECT id FROM users WHERE email = ?', [email]);
  if (rows.length) return rows[0].id;
  const [r] = await pool.execute('INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)', [name, email, hash, role]);
  return r.insertId;
}

async function wipeDriver(userId) {
  await pool.execute('DELETE FROM summons WHERE plate_number IN (SELECT plate_number FROM vehicles WHERE user_id = ?)', [userId]);
  await pool.execute('DELETE FROM payments WHERE user_id = ?', [userId]);
  await pool.execute('DELETE FROM parking_sessions WHERE vehicle_id IN (SELECT id FROM vehicles WHERE user_id = ?)', [userId]);
  await pool.execute('DELETE FROM notifications WHERE user_id = ?', [userId]);
}

async function userIdOf(email) {
  const [rows] = await pool.execute('SELECT id FROM users WHERE email = ?', [email]);
  return rows.length ? rows[0].id : null;
}

async function setup() {
  const hash = await bcrypt.hash(PASSWORD, 10);
  for (let n = 1; n <= DRIVERS; n++) {
    await ensureUser(`Participant ${pad(n)}`, driverEmail(n), 'driver', hash);
  }
  for (let n = 1; n <= OFFICERS; n++) {
    await ensureUser(`UAT Officer ${n}`, officerEmail(n), 'officer', hash);
  }
  console.log(`Created or found ${DRIVERS} driver and ${OFFICERS} officer accounts. Password: ${PASSWORD}`);
  console.log('Drivers start with NO vehicle, so task D2 (add a vehicle) is real. Officer accounts are ready to use.');
}

async function reset(which) {
  await pool.execute("DELETE FROM summons WHERE officer_id IN (SELECT id FROM users WHERE email LIKE 'uat.officer%@parkahead.test')");
  const list = which === 'all' ? Array.from({ length: DRIVERS }, (_, i) => i + 1) : [Number(which)];
  for (const n of list) {
    const id = await userIdOf(driverEmail(n));
    if (!id) { console.log(`No account for participant ${pad(n)}. Run setup first.`); continue; }
    await wipeDriver(id);
    // Back to a first-time user: no vehicles, default notification settings
    await pool.execute('DELETE FROM vehicles WHERE user_id = ?', [id]);
    await pool.execute('UPDATE users SET token_version = token_version + 1 WHERE id = ?', [id]); // signs the phone out
    console.log(`Reset participant ${pad(n)} (${driverEmail(n)})`);
  }
}

async function summons(n) {
  const id = await userIdOf(driverEmail(n));
  if (!id) throw new Error('Run setup first');
  const [veh] = await pool.execute('SELECT id, plate_number FROM vehicles WHERE user_id = ? ORDER BY id LIMIT 1', [id]);
  if (!veh.length) throw new Error(`Participant ${pad(n)} has no vehicle yet. Do this after task D2.`);
  const [zones] = await pool.execute('SELECT id FROM parking_zones ORDER BY id LIMIT 1');
  const [off] = await pool.execute('SELECT id FROM users WHERE email = ?', [officerEmail(1)]);
  await pool.execute(
    'INSERT INTO summons (vehicle_id, plate_number, officer_id, zone_id, offence, fine_amount, status) VALUES (?, ?, ?, ?, ?, 30, \'UNPAID\')',
    [veh[0].id, veh[0].plate_number, off[0].id, zones[0].id, 'Parking without valid payment']
  );
  console.log(`Issued an unpaid RM 30 summons to ${veh[0].plate_number}.`);
}

async function remove() {
  const [rows] = await pool.execute("SELECT id FROM users WHERE email LIKE 'uat.%@parkahead.test'");
  for (const r of rows) {
    await wipeDriver(r.id);
    await pool.execute('DELETE FROM summons WHERE officer_id = ?', [r.id]).catch(() => {});
    await pool.execute('DELETE FROM vehicles WHERE user_id = ?', [r.id]);
    await pool.execute('DELETE FROM users WHERE id = ?', [r.id]);
  }
  console.log(`Removed ${rows.length} UAT accounts.`);
}

(async () => {
  const [cmd, arg] = process.argv.slice(2);
  try {
    if (cmd === 'setup') await setup();
    else if (cmd === 'reset' && arg) await reset(arg);
    else if (cmd === 'summons' && arg) await summons(Number(arg));
    else if (cmd === 'remove') await remove();
    else console.log('Usage: node scripts/uat.js setup | reset <n|all> | summons <n> | remove');
  } catch (e) {
    console.error('Failed:', e.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
})();
