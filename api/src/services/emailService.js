const nodemailer = require('nodemailer');
const demo = require('../utils/demoState');

const isConfigured = () => Boolean(process.env.SMTP_HOST && process.env.SMTP_USER && process.env.SMTP_PASS);

let transport = null;
let transportKey = '';

// One transport, recreated only if the settings change
function getTransport() {
  const key = [process.env.SMTP_HOST, process.env.SMTP_PORT, process.env.SMTP_USER].join('|');
  if (!transport || key !== transportKey) {
    const port = Number(process.env.SMTP_PORT || 587);
    transport = nodemailer.createTransport({
      host: process.env.SMTP_HOST,
      port,
      secure: port === 465, // 465 is implicit TLS; 587 upgrades with STARTTLS
      auth: { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS }
    });
    transportKey = key;
  }
  return transport;
}

/**
 * Sends one email. Never throws: a mail problem must not break the request that asked for it.
 * `demoNote` is printed in the server console when DEMO_MODE=true and the email is not set up
 * or could not be sent, so a presentation can show the whole flow without a working mail account.
 */
async function send({ to, subject, text, demoNote }) {
  if (!isConfigured()) {
    if (demo.enabled() && demoNote) console.log(`[mail:demo] to ${to}: ${demoNote}`);
    else console.warn('[mail] SMTP is not configured, so no email was sent');
    return false;
  }
  try {
    await getTransport().sendMail({ from: process.env.MAIL_FROM || process.env.SMTP_USER, to, subject, text });
    return true;
  } catch (err) {
    console.error('[mail] could not send:', err.message);
    // In demo mode, a failed send must not block a presentation: show the code here instead
    if (demo.enabled() && demoNote) console.log(`[mail:demo] to ${to}: ${demoNote}`);
    return false;
  }
}

module.exports = { send, isConfigured };
