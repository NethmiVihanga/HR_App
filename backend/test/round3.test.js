// Profile photos, team chat, full moon (Poya) holidays and the month
// absence calendar.
import assert from 'node:assert/strict';
import { after, before, describe, test } from 'node:test';

import { startTestServer } from './helpers.js';

let t;
let call;
let admin;
let staff;
let staffId;

// A tiny valid JPEG/PNG header is enough: the API checks the format bytes.
const fakeJpeg = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(400, 7)]).toString('base64');

before(async () => {
  t = await startTestServer({ start: '2026-11-17T06:00:00Z' });
  call = t.call;
  await t.services.users.createUser({
    fullName: 'HR Admin',
    email: 'hr@i4matrix.com',
    password: 'admin1234',
    role: 'admin',
    status: 'active',
    department: 'Human Resources',
  });
  staffId = (
    await t.services.users.createUser({
      fullName: 'Kavindi Perera',
      email: 'kavindi@test.lk',
      password: 'secure123',
      role: 'employee',
      status: 'active',
      department: 'Mobile App Development',
      joinDate: '2026-01-05',
    })
  ).id;
  const login = async (email, password) =>
    (await call('POST', '/api/auth/login', { body: { email, password } })).json.token;
  admin = await login('hr@i4matrix.com', 'admin1234');
  staff = await login('kavindi@test.lk', 'secure123');
  await call('POST', '/api/me/devices', { token: admin, body: { token: 'admin-phone-token-0001' } });
});

after(() => t.close());

describe('profile photo', () => {
  test('upload, everyone can see it, and remove it', async () => {
    const up = await call('PUT', '/api/me/avatar', { token: staff, body: { image: fakeJpeg } });
    assert.equal(up.status, 200, JSON.stringify(up.json));
    assert.ok(up.json.user.avatarVersion, 'version changes so apps refetch');

    const res = await fetch(`${t.base}/api/avatars/${staffId}`, { headers: { Authorization: `Bearer ${admin}` } });
    assert.equal(res.status, 200);
    assert.equal(res.headers.get('content-type'), 'image/jpeg');

    const dir = await call('GET', '/api/directory', { token: admin });
    assert.ok(dir.json.people.find((p) => p.id === staffId).avatarVersion);

    await call('DELETE', '/api/me/avatar', { token: staff });
    const gone = await fetch(`${t.base}/api/avatars/${staffId}`, { headers: { Authorization: `Bearer ${admin}` } });
    assert.equal(gone.status, 404);
  });

  test('only real images are accepted', async () => {
    const text = Buffer.from('x'.repeat(300)).toString('base64');
    const bad = await call('PUT', '/api/me/avatar', { token: staff, body: { image: text } });
    assert.equal(bad.status, 422);
  });
});

describe('team chat', () => {
  test('messages are shared with everyone and pushed to other phones', async () => {
    const sent = await call('POST', '/api/chat', { token: staff, body: { text: 'Good morning team!' } });
    assert.equal(sent.status, 201);
    await new Promise((r) => setTimeout(r, 30));

    const list = await call('GET', '/api/chat', { token: admin });
    assert.equal(list.json.messages.at(-1).text, 'Good morning team!');
    assert.equal(list.json.messages.at(-1).name, 'Kavindi Perera');
    assert.ok(t.push.sent.some((m) => m.body === 'Good morning team!' && m.tokens.includes('admin-phone-token-0001')));

    const inbox = await call('GET', '/api/me/notifications', { token: admin });
    assert.ok(!inbox.json.notifications.some((n) => n.type === 'chat'), 'chat does not fill the bell');
  });

  test('only the author or an admin can delete a message', async () => {
    const mine = (await call('POST', '/api/chat', { token: admin, body: { text: 'Meeting at 3' } })).json.message;
    const denied = await call('DELETE', `/api/chat/${mine.id}`, { token: staff });
    assert.equal(denied.status, 403);
    const ok = await call('DELETE', `/api/chat/${mine.id}`, { token: admin });
    assert.equal(ok.status, 200);
  });
});

describe('holidays and the absence calendar', () => {
  test('HR adds every full moon (Poya) day of a year; employees cannot', async () => {
    const res = await call('POST', '/api/admin/holidays/full-moons', { token: admin, body: { year: 2026 } });
    assert.equal(res.status, 200, JSON.stringify(res.json));
    assert.equal(res.json.added.length, 13, '2026 has 13 full moons');
    assert.ok(res.json.holidays.some((h) => h.date === '2026-11-24' && h.name === 'Full Moon Poya Day'));

    const again = await call('POST', '/api/admin/holidays/full-moons', { token: admin, body: { year: 2026 } });
    assert.equal(again.json.added.length, 0, 'running it twice adds nothing');

    const denied = await call('POST', '/api/admin/holidays/full-moons', { token: staff, body: { year: 2026 } });
    assert.equal(denied.status, 403);
  });

  test('the month calendar shows absences day by day', async () => {
    const res = await call('GET', '/api/admin/attendance/month?month=2026-11', { token: admin });
    assert.equal(res.status, 200);
    const byDate = Object.fromEntries(res.json.days.map((d) => [d.date, d]));
    assert.equal(byDate['2026-11-16'].absent, 1, 'Kavindi did not check in on Monday');
    assert.equal(byDate['2026-11-15'].working, false, 'Sunday');
    assert.equal(res.json.days.at(-1).date, '2026-11-17', 'up to today');
  });
});
