import assert from 'node:assert/strict';
import { test } from 'node:test';

import { createApp } from '../src/app.js';
import { MemoryStore } from '../src/db/memory-store.js';
import { createPushHub } from '../src/realtime/push-hub.js';
import { createServices } from '../src/services/index.js';
import { inBackground, setBackgroundRunner } from '../src/utils/background.js';

function fakeMessaging() {
  const sent = [];
  return {
    sent,
    async sendEachForMulticast(message) {
      sent.push(message);
      return { responses: message.tokens.map(() => ({ success: true })) };
    },
  };
}

async function seed() {
  const store = new MemoryStore();
  await store.set('users', 'admin1', { role: 'admin', status: 'active' });
  await store.set('users', 'admin2', { role: 'admin', status: 'deactivated' });
  await store.set('users', 'emp1', { role: 'employee', status: 'active' });
  await store.set('users', 'emp2', { role: 'employee', status: 'active' });
  await store.set('deviceTokens', 'a', { userId: 'admin1', token: 'tok-admin1' });
  await store.set('deviceTokens', 'b', { userId: 'admin2', token: 'tok-admin2' });
  await store.set('deviceTokens', 'c', { userId: 'emp1', token: 'tok-emp1' });
  await store.set('deviceTokens', 'd', { userId: 'emp2', token: 'tok-emp2' });
  return store;
}

test('live updates go to the right phones as silent data messages', async () => {
  const store = await seed();
  const messaging = fakeMessaging();
  const hub = createPushHub({ store, messaging });

  const tokensFor = async (type, opts) => {
    messaging.sent.length = 0;
    await hub.publish(type, opts);
    return messaging.sent.flatMap((m) => m.tokens).sort();
  };

  // default: active admins + the affected person
  assert.deepEqual(await tokensFor('leave', { userId: 'emp1' }), ['tok-admin1', 'tok-emp1']);
  assert.deepEqual(await tokensFor('payslip', { userId: 'emp2', audience: 'user' }), ['tok-emp2']);
  assert.deepEqual(await tokensFor('payroll', { audience: 'admins' }), ['tok-admin1']);
  assert.deepEqual(await tokensFor('chat', { audience: 'all' }), [
    'tok-admin1',
    'tok-admin2',
    'tok-emp1',
    'tok-emp2',
  ]);

  const [message] = messaging.sent;
  assert.equal(message.notification, undefined, 'silent: nothing in the notification shade');
  assert.equal(message.data.live, '1');
  assert.equal(message.data.type, 'chat');
  assert.equal(message.android.priority, 'normal');
});

test('a failing push never breaks the action that caused it', async () => {
  const store = await seed();
  const hub = createPushHub({
    store,
    messaging: {
      async sendEachForMulticast() {
        throw new Error('FCM down');
      },
    },
  });
  const original = console.error;
  console.error = () => {};
  try {
    await assert.doesNotReject(hub.publish('leave', { userId: 'emp1' }));
  } finally {
    console.error = original;
  }
});

test('background work is handed to the host so it is not cut off', async () => {
  const kept = [];
  setBackgroundRunner((p) => kept.push(p));
  try {
    let done = false;
    await inBackground(async () => {
      done = true;
    });
    assert.equal(kept.length, 1);
    assert.equal(done, true);
  } finally {
    setBackgroundRunner(null);
  }
});

test('health says how live updates arrive', async () => {
  const services = createServices({ store: new MemoryStore(), jwtSecret: 'test-secret-0123456789-0123456789-abcdef' });
  for (const live of ['socket', 'push']) {
    const app = createApp({ services, logRequests: false, live });
    const server = app.listen(0);
    await new Promise((r) => server.once('listening', r));
    try {
      const res = await fetch(`http://127.0.0.1:${server.address().port}/api/health`);
      assert.equal((await res.json()).live, live);
    } finally {
      server.close();
    }
  }
});
