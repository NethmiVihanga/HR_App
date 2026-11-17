import { createHash, createHmac, randomInt, timingSafeEqual } from 'node:crypto';

import { AppError } from '../utils/app-error.js';

export const CODE_TTL_MINUTES = 10;
export const RESEND_AFTER_SECONDS = 60;
export const MAX_ATTEMPTS = 5;

const COLLECTION = 'verificationCodes';
const emailHash = (email) => createHash('sha256').update(email).digest('hex');

/**
 * One-time 6-digit codes for email verification and password reset.
 * verificationCodes/{purpose}_{sha256(email)} → { codeHash, attempts, sentAt, expiresAt }
 * Only an HMAC of the code is stored, never the code itself.
 */
export function createVerificationService({ store, clock, secret }) {
  const hmac = (code) => createHmac('sha256', secret).update(code).digest();
  const idFor = (purpose, email) => `${purpose}_${emailHash(email)}`;

  /** Creates a fresh code (respecting the resend cooldown) and returns it for emailing. */
  async function issue(purpose, email) {
    const id = idFor(purpose, email);
    const now = clock().getTime();
    const existing = await store.get(COLLECTION, id);
    if (existing) {
      const wait = Math.ceil((Date.parse(existing.sentAt) + RESEND_AFTER_SECONDS * 1000 - now) / 1000);
      if (wait > 0) {
        throw new AppError(429, 'CODE_COOLDOWN', `Please wait ${wait}s before requesting another code.`, {
          retryAfterSeconds: wait,
        });
      }
    }
    const code = String(randomInt(0, 1_000_000)).padStart(6, '0');
    await store.set(COLLECTION, id, {
      purpose,
      codeHash: hmac(code).toString('hex'),
      attempts: 0,
      sentAt: new Date(now).toISOString(),
      expiresAt: new Date(now + CODE_TTL_MINUTES * 60_000).toISOString(),
    });
    return { code, expiresInSeconds: CODE_TTL_MINUTES * 60, resendInSeconds: RESEND_AFTER_SECONDS };
  }

  /** Throws unless `code` is the latest, unexpired code. A correct code is consumed. */
  async function consume(purpose, email, code) {
    const id = idFor(purpose, email);
    const doc = await store.get(COLLECTION, id);
    if (!doc || Date.parse(doc.expiresAt) < clock().getTime()) {
      throw new AppError(400, 'CODE_EXPIRED', 'This code has expired. Please request a new one.');
    }
    if (doc.attempts >= MAX_ATTEMPTS) {
      throw new AppError(429, 'TOO_MANY_ATTEMPTS', 'Too many incorrect attempts. Please request a new code.');
    }
    const ok = timingSafeEqual(Buffer.from(doc.codeHash, 'hex'), hmac(String(code)));
    if (!ok) {
      const attempts = doc.attempts + 1;
      await store.update(COLLECTION, id, { attempts });
      const left = MAX_ATTEMPTS - attempts;
      throw left > 0
        ? new AppError(400, 'CODE_INVALID', `That code isn't right. ${left} attempt${left === 1 ? '' : 's'} left.`)
        : new AppError(429, 'TOO_MANY_ATTEMPTS', 'Too many incorrect attempts. Please request a new code.');
    }
    await store.delete(COLLECTION, id);
  }

  return { issue, consume };
}
