import { promises as dns } from 'node:dns';

import { AppError } from './app-error.js';

const UNREACHABLE = new Set(['ENOTFOUND', 'ENODATA', 'NXDOMAIN', 'ESERVFAIL']);

const withTimeout = (promise, ms) =>
  Promise.race([promise, new Promise((_, reject) => setTimeout(() => reject(Object.assign(new Error('timeout'), { code: 'ETIMEOUT' })), ms))]);

/**
 * Rejects email addresses whose domain cannot receive mail (typos like
 * "gmail.con", made-up domains, or domains that publish a "null MX").
 * If DNS itself is unavailable we let the address through — the emailed code
 * still proves ownership.
 */
export async function checkEmailDomain(email) {
  const domain = email.split('@')[1];
  const reject = () => {
    throw AppError.validation("This email address can't receive mail. Please check it for typos.", [
      { field: 'email', message: "This email address can't receive mail." },
    ]);
  };
  try {
    const mx = await withTimeout(dns.resolveMx(domain), 4000);
    const usable = mx.filter((r) => r.exchange && r.exchange !== '.');
    if (usable.length > 0) return;
    if (mx.length > 0) reject(); // RFC 7505 null MX: the domain explicitly accepts no mail
  } catch (err) {
    if (err instanceof AppError) throw err;
    if (!UNREACHABLE.has(err.code)) return; // DNS problem on our side — don't block sign-ups
  }
  // No MX record: mail falls back to the domain's address record (RFC 5321).
  try {
    const a = await withTimeout(dns.resolve(domain), 4000);
    if (a.length > 0) return;
  } catch (err) {
    if (!UNREACHABLE.has(err.code)) return;
  }
  reject();
}
