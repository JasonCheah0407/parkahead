const clock = require('../utils/clock');
const demo = require('../utils/demoState');
const { inMY } = require('../utils/time');
const { labelOf } = require('../config/paymentMethods');

// Simulated payment gateway (your proposal lists simulated payments as a limitation).
// A failure can be forced for testing, except on a real production server (demo mode counts as not real).
async function charge({ userId, amount, simulateFailure = false }) {
  const allowed = process.env.NODE_ENV !== 'production' || demo.enabled();
  if (simulateFailure && allowed) {
    return { success: false };
  }
  return { success: true };
}

/**
 * Saves a successful payment and gives it a reference number such as PA-20261118-000123.
 * `db` is the connection the caller is using, so this joins the caller's transaction.
 * `paidAtSql` is optional: leave it out to use the database's own clock.
 */
async function recordPayment(db, { userId, type, referenceId, amount, method = null, paidAtSql = null }) {
  const cols = ['user_id', 'type', 'reference_id', 'amount', 'status', 'method'];
  const vals = [userId, type, referenceId, amount, 'SUCCESS', method];
  if (paidAtSql) {
    cols.push('paid_at');
    vals.push(paidAtSql);
  }
  const [ins] = await db.execute(
    `INSERT INTO payments (${cols.join(', ')}) VALUES (${cols.map(() => '?').join(', ')})`,
    vals
  );
  const reference = `PA-${inMY(clock.now()).format('YYYYMMDD')}-${String(ins.insertId).padStart(6, '0')}`;
  await db.execute('UPDATE payments SET reference = ? WHERE id = ?', [reference, ins.insertId]);
  const [[row]] = await db.execute('SELECT paid_at FROM payments WHERE id = ?', [ins.insertId]);
  return { id: ins.insertId, reference, method, method_label: labelOf(method), paid_at: row.paid_at };
}

module.exports = { charge, recordPayment };
