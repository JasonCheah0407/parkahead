const fs = require('fs');
const path = require('path');
const { initializeApp, cert, getApps } = require('firebase-admin/app');
const { getMessaging: getAdminMessaging } = require('firebase-admin/messaging');

let messaging = null;
let initialised = false;

function getMessaging() {
  if (initialised) return messaging;
  initialised = true;

  const file = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!file) {
    console.warn('[firebase] FIREBASE_SERVICE_ACCOUNT not set: push disabled (inbox still works)');
    return null;
  }
  try {
    const json = JSON.parse(fs.readFileSync(path.resolve(process.cwd(), file), 'utf8'));
    const app = getApps().length > 0 ? getApps()[0] : initializeApp({ credential: cert(json) });
    messaging = getAdminMessaging(app);
    console.log('[firebase] push notifications enabled');
  } catch (err) {
    console.error('[firebase] failed to initialise:', err.message);
  }
  return messaging;
}

module.exports = { getMessaging };