import { readFileSync } from 'node:fs';
import path from 'node:path';
import { applicationDefault, cert, getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

import { env } from './env.js';

let db;

/**
 * Returns a Firestore instance, initialising firebase-admin on first use.
 *
 * Credentials come from FIREBASE_SERVICE_ACCOUNT_PATH when set, otherwise from
 * Application Default Credentials (GOOGLE_APPLICATION_CREDENTIALS, or the
 * runtime identity on Google Cloud).
 */
export function getDb() {
  if (db) return db;

  let credential;
  let projectId = env.firebaseProjectId;

  if (env.firebaseServiceAccountJson) {
    // Hosted servers (e.g. Render) get the key as an environment variable:
    // the JSON itself, or the JSON base64-encoded.
    const raw = env.firebaseServiceAccountJson.trim();
    const json = raw.startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
    const serviceAccount = JSON.parse(json);
    credential = cert(serviceAccount);
    projectId ??= serviceAccount.project_id;
  } else if (env.firebaseServiceAccountPath) {
    const file = path.resolve(process.cwd(), env.firebaseServiceAccountPath);
    let serviceAccount;
    try {
      serviceAccount = JSON.parse(readFileSync(file, 'utf8'));
    } catch (err) {
      throw new Error(
        `Could not read the Firebase service account at ${file}. ` +
          'Download it from Firebase console → Project settings → Service accounts. ' +
          `(${err.message})`,
      );
    }
    credential = cert(serviceAccount);
    projectId ??= serviceAccount.project_id;
  } else {
    credential = applicationDefault();
  }

  const app = getApps()[0] ?? initializeApp({ credential, projectId });
  db = getFirestore(app);
  // REST instead of a long-lived gRPC channel: a dropped connection fails fast
  // and retries, instead of stalling requests for up to a minute.
  db.settings({ ignoreUndefinedProperties: true, preferRest: true });
  return db;
}
