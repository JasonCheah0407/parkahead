// Simulated payment gateway (your proposal lists simulated payments as a limitation)
async function charge({ userId, amount, simulateFailure = false }) {
  if (simulateFailure && process.env.NODE_ENV !== 'production') {
    return { success: false };
  }
  return { success: true };
}

module.exports = { charge };