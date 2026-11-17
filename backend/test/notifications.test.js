// Live notifications: HR hears about leave and letters, employees hear back,
// and phones get a push even when the app is closed.
import assert from 'node:assert/strict';
import { after, before, describe, test } from 'node:test';

import { startTestServer } from './helpers.js';

let t;
let call;
let admin;
let staff;
let staffId;

// Pushes are sent in the background; also move the (frozen) test clock on so
// each step's notifications are newer than the last, as in real life.
const settle = () => new Promise((r) => setTimeout(r, 30));
const later = () => t.clock.advance(60_000);

before(async () => {
  t = await startTestServer({ start: '2026-11-17T04:00:00Z' });
  call = t.call;
  await t.services.users.createUser({
    fullName: 'HR Admin',
    email: 'hr@i4matrix.com',
    password: 'admin1234',
    role: 'admin',
    status: 'active',
    department: 'Human Resources',
  });
  const s = await t.services.users.createUser({
    fullName: 'Kavindi Perera',
    email: 'kavindi@test.lk',
    password: 'secure123',
    role: 'employee',
    status: 'active',
    department: 'Mobile App Development',
    joinDate: '2026-01-05',
  });
  staffId = s.id;
  admin = (await call('POST', '/api/auth/login', { body: { email: 'hr@i4matrix.com', password: 'admin1234' } })).json
    .token;
  staff = (await call('POST', '/api/auth/login', { body: { email: 'kavindi@test.lk', password: 'secure123' } })).json
    .token;
  await call('POST', '/api/me/devices', { token: admin, body: { token: 'admin-phone-token-0001' } });
  await call('POST', '/api/me/devices', { token: staff, body: { token: 'staff-phone-token-0001' } });
});

after(() => t.close());

describe('notifications', () => {
  test('a leave request reaches HR in the app and on their phone', async () => {
    const res = await call('POST', '/api/me/leaves', {
      token: staff,
      body: { type: 'annual', startDate: '2026-11-23', endDate: '2026-11-24', reason: 'Family event' },
    });
    assert.equal(res.status, 201, JSON.stringify(res.json));
    await settle();

    const inbox = await call('GET', '/api/me/notifications', { token: admin });
    assert.equal(inbox.json.unread, 1);
    assert.equal(inbox.json.notifications[0].title, 'New leave request');
    assert.match(inbox.json.notifications[0].body, /Kavindi Perera asked for 2 days of annual leave/);

    const pushed = t.push.sent.find((m) => m.title === 'New leave request');
    assert.deepEqual(pushed.tokens, ['admin-phone-token-0001'], 'pushed to the admin phone only');
  });

  test('the employee hears back when HR decides', async () => {
    later();
    const [pending] = (await call('GET', '/api/admin/leaves?status=pending', { token: admin })).json.leaves;
    await call('POST', `/api/admin/leaves/${pending.id}/approve`, { token: admin, body: { note: 'Enjoy!' } });
    await settle();

    const inbox = await call('GET', '/api/me/notifications', { token: staff });
    assert.equal(inbox.json.notifications[0].title, 'Leave approved');
    assert.match(inbox.json.notifications[0].body, /approved: Enjoy!/);
    assert.ok(t.push.sent.some((m) => m.title === 'Leave approved' && m.tokens.includes('staff-phone-token-0001')));
  });

  test('letters go to HR and tell the employee it is ready', async () => {
    later();
    await call('POST', '/api/me/letters', { token: staff, body: { type: 'service', purpose: 'Bank loan' } });
    await settle();
    const hr = await call('GET', '/api/me/notifications', { token: admin });
    assert.equal(hr.json.notifications[0].title, 'Letter requested');
    assert.match(hr.json.notifications[0].body, /Kavindi Perera got a service letter for: Bank loan/);
    const me = await call('GET', '/api/me/notifications', { token: staff });
    assert.equal(me.json.notifications[0].title, 'Your service letter is ready');
  });

  test('announcements reach everyone except the author', async () => {
    later();
    await call('POST', '/api/admin/announcements', { token: admin, body: { title: 'Team lunch', body: 'Friday at 1 PM' } });
    await settle();
    const me = await call('GET', '/api/me/notifications', { token: staff });
    assert.equal(me.json.notifications[0].title, 'Team lunch');
    const hr = await call('GET', '/api/me/notifications', { token: admin });
    assert.ok(!hr.json.notifications.some((x) => x.title === 'Team lunch'));
  });

  test('mark as read, and a signed-out phone stops getting pushes', async () => {
    const read = await call('POST', '/api/me/notifications/read', { token: staff, body: {} });
    assert.equal(read.json.unread, 0);

    await call('POST', '/api/me/devices/remove', { token: staff, body: { token: 'staff-phone-token-0001' } });
    const before = t.push.sent.length;
    await t.services.notifications.send([staffId], { title: 'Ping', body: 'x' });
    assert.equal(t.push.sent.length, before, 'no phone left to push to');
  });
});
