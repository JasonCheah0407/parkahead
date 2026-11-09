const request = require('supertest');
const dayjs = require('dayjs');
const app = require('../src/app');
const pool = require('../src/config/db');
const { inMY } = require('../src/utils/time');

const api = () => request(app);
const rand = () => Math.random().toString(36).slice(2, 8).toUpperCase();

const created = { userIds: [], plates: [] };

async function registerDriver() {
  const id = rand();
  const body = { name: `Jest ${id}`, email: `jest_${id.toLowerCase()}@test.local`, password: 'Passw0rd!x' };
  const res = await api().post('/auth/register').send(body);
  if (res.status !== 201) throw new Error(`register failed: ${res.status} ${JSON.stringify(res.body)}`);
  created.userIds.push(res.body.user.id);
  return { ...body, id: res.body.user.id, token: res.body.token };
}

async function loginOfficer() {
  const res = await api().post('/auth/login').send({ email: 'officer@parkahead.test', password: 'Officer@123' });
  if (res.status !== 200) throw new Error('officer@parkahead.test could not log in: run api/sql/seed.sql');
  return res.body.token;
}

const bearer = (token) => ({ Authorization: `Bearer ${token}` });

async function addVehicle(driver, plate = `JT${rand()}`) {
  const res = await api().post('/vehicles').set(bearer(driver.token)).send({ plate_number: plate, vehicle_type: 'Car' });
  if (res.status !== 201) throw new Error(`add vehicle failed: ${res.status} ${JSON.stringify(res.body)}`);
  created.plates.push(res.body.vehicle.plate_number);
  return res.body.vehicle;
}

// First day (from tomorrow, within the 7-day window) that is not a Sunday
function bookableDate(offset = 1) {
  let d = inMY(dayjs()).add(offset, 'day');
  while (d.day() === 0) d = d.add(1, 'day');
  return d.format('YYYY-MM-DD');
}

function nextSunday() {
  let d = inMY(dayjs());
  while (d.day() !== 0) d = d.add(1, 'day');
  return d.format('YYYY-MM-DD');
}

async function cleanup() {
  if (created.plates.length) {
    await pool.query('DELETE FROM summons WHERE plate_number IN (?)', [created.plates]);
  }
  if (created.userIds.length) {
    await pool.query('DELETE FROM payments WHERE user_id IN (?)', [created.userIds]);
    await pool.query('DELETE FROM users WHERE id IN (?)', [created.userIds]); // cascades to vehicles, sessions, notifications
  }
  created.userIds.length = 0;
  created.plates.length = 0;
}

module.exports = { created, api, pool, bearer, rand, registerDriver, loginOfficer, addVehicle, bookableDate, nextSunday, cleanup };
