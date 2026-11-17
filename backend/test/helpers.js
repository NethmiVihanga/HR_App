import { once } from 'node:events';
import { createServer } from 'node:http';

import { createApp } from '../src/app.js';
import { MemoryStore } from '../src/db/memory-store.js';
import { createMemoryMailer } from '../src/mail/mailer.js';
import { createHub } from '../src/realtime/hub.js';
import { attachRealtime } from '../src/realtime/ws.js';
import { createServices } from '../src/services/index.js';
import { createMemoryPush } from '../src/services/notifications.service.js';
import { AppError } from '../src/utils/app-error.js';

/**
 * A full API on a random port with an in-memory database, a controllable
 * clock, a mailbox you can read, and a fake DNS check that rejects *.invalid.
 */
export async function startTestServer({
  start = '2026-11-16T03:35:00Z',
  mailer = createMemoryMailer(),
  adminSignupCode = 'TEST-ADMIN-CODE',
  push = createMemoryPush(),
} = {}) {
  let now = new Date(start);
  const clock = {
    now: () => now,
    /** Set Colombo (UTC+05:30) local time. */
    setLocal: (date, hhmm) => (now = new Date(`${date}T${hhmm}:00+05:30`)),
    advance: (ms) => (now = new Date(now.getTime() + ms)),
  };
  const hub = createHub();
  const services = createServices({
    store: new MemoryStore(),
    hub,
    mailer,
    clock: clock.now,
    jwtSecret: 'test-secret-0123456789-0123456789-abcdef',
    bcryptRounds: 4,
    adminSignupCode,
    push,
    checkEmailDomain: async (email) => {
      if (email.endsWith('.invalid')) {
        throw AppError.validation("This email address can't receive mail. Please check it for typos.");
      }
    },
  });
  const server = createServer(createApp({ services, logRequests: false, rateLimitPerWindow: 10_000 }));
  attachRealtime(server, { hub, authenticate: services.auth.authenticate });
  server.listen(0);
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;

  async function call(method, path, { body, token, headers } = {}) {
    const res = await fetch(base + path, {
      method,
      headers: {
        ...(body ? { 'Content-Type': 'application/json' } : {}),
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
        ...headers,
      },
      body: body ? JSON.stringify(body) : undefined,
    });
    return { status: res.status, json: await res.json() };
  }

  const mailsTo = (to) => mailer.sent.filter((m) => m.to === to);

  /** The 6-digit code in the latest email to `to`. */
  function lastCode(to) {
    const mail = mailsTo(to).at(-1);
    return mail?.text.match(/\b(\d{6})\b/)?.[1];
  }

  return { base, server, services, clock, mailer, push, call, mailsTo, lastCode, close: () => server.close() };
}
