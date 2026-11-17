import { env } from './config/env.js';
import { createApp } from './app.js';
import { createStore } from './db/index.js';
import { createMailer } from './mail/mailer.js';
import { createHub } from './realtime/hub.js';
import { createPushHub } from './realtime/push-hub.js';
import { createFcmPush } from './services/notifications.service.js';
import { createServices } from './services/index.js';

/**
 * Builds the API from the environment. Shared by the normal server
 * (server.js, live updates over WebSocket) and the serverless entry
 * (api/index.js, live updates as silent Firebase messages).
 *
 *   live: 'socket' | 'push'
 *   checkConnections: test Firestore and SMTP at start-up and log the result
 */
export async function buildApi({ live = 'socket', checkConnections = true, trustProxy } = {}) {
  const store = await createStore(env);

  if (env.dbDriver === 'memory') {
    console.warn('⚠  DB_DRIVER=memory — data lives in RAM and is lost on restart.');
  } else if (checkConnections) {
    try {
      await store.ping();
      console.log('✓  Connected to Firebase Firestore');
    } catch (err) {
      console.error(
        '✗  Could not reach Firestore. Check FIREBASE_SERVICE_ACCOUNT_PATH and that Firestore is ' +
          `enabled for the project.\n   ${err.message}`,
      );
    }
  }

  const mailer = createMailer(env.mail);
  if (checkConnections) {
    if (mailer.driver === 'smtp') {
      try {
        await mailer.verify();
        console.log(`✓  Email ready (SMTP ${env.mail.host} as ${env.mail.user})`);
      } catch (err) {
        console.error(`✗  SMTP login failed — emails will not be sent. Check SMTP_* in .env.
   ${err.message}`);
      }
    } else {
      console.warn('⚠  MAIL_DRIVER=console — emails (verification codes, alerts) are printed here, not sent.');
    }
  }

  // Phone push notifications through Firebase Cloud Messaging (same project).
  let push;
  let messaging;
  if (env.dbDriver !== 'memory') {
    const { getApps } = await import('firebase-admin/app');
    const { getMessaging } = await import('firebase-admin/messaging');
    messaging = getMessaging(getApps()[0]);
    push = createFcmPush(messaging);
    if (checkConnections) console.log('✓  Push notifications ready (Firebase Cloud Messaging)');
  }

  const hub = live === 'push' && messaging ? createPushHub({ store, messaging }) : createHub();
  const services = createServices({
    store,
    hub,
    mailer,
    loginAlerts: env.loginAlerts,
    adminSignupCode: env.adminSignupCode,
    push,
    jwtSecret: env.jwtSecret,
    jwtExpiresIn: env.jwtExpiresIn,
    bcryptRounds: env.bcryptRounds,
  });

  const app = createApp({
    services,
    corsOrigins: env.corsOrigins,
    rateLimitPerWindow: env.authRateLimit,
    isProduction: env.isProduction,
    live: live === 'push' && messaging ? 'push' : 'socket',
    trustProxy,
  });

  return { app, services, hub };
}
