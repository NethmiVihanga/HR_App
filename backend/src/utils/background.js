/**
 * Work that may finish after the response is sent (emails, phone pushes,
 * live-update pings). On a normal server it simply runs. On a serverless
 * host (Vercel) the function is frozen once the response ends, so the host's
 * `waitUntil` is registered here to keep it alive until the work is done.
 */
let keepAlive = null;

export function setBackgroundRunner(fn) {
  keepAlive = fn;
}

/** Runs a promise in the background. Never throws; failures are logged. */
export function inBackground(work, label = 'background') {
  const p = Promise.resolve()
    .then(() => (typeof work === 'function' ? work() : work))
    .catch((err) => console.error(`[${label}] failed:`, err?.message ?? err));
  keepAlive?.(p);
  return p;
}
