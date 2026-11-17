// Real join dates (the app is newer than the company) and attendance that
// only counts from the day the company started using the app.
import assert from 'node:assert/strict';
import { after, before, describe, test } from 'node:test';

import { startTestServer } from './helpers.js';

let t;
let call;

const body = (email, extra = {}) => ({
  fullName: 'Ishara Fernando',
  email,
  password: 'secure123',
  phone: '0771234567',
  department: 'Mobile App Development',
  ...extra,
});

const login = async (email) =>
  (await call('POST', '/api/auth/login', { body: { email, password: 'secure123' } })).json;

before(async () => {
  // 17 Nov 2026, 10:30 in Colombo
  t = await startTestServer({ start: '2026-11-17T05:00:00Z' });
  call = t.call;
});

after(() => t.close());

describe('join date at sign-up', () => {
  test('employees must say when they joined, and it cannot be in the future', async () => {
    const missing = await call('POST', '/api/auth/register', { body: body('a@test.lk') });
    assert.equal(missing.status, 422);
    assert.equal(missing.json.error.details.field, 'joinDate');

    const future = await call('POST', '/api/auth/register', { body: body('b@test.lk', { joinDate: '2027-01-01' }) });
    assert.equal(future.status, 422);
  });

  test('an intern who joined months ago gets the right internship end date', async () => {
    const e = 'old.intern@test.lk';
    await call('POST', '/api/auth/register', {
      body: body(e, { employmentType: 'intern', joinDate: '2026-07-01' }),
    });
    const v = await call('POST', '/api/auth/verify-email', { body: { email: e, code: t.lastCode(e) } });
    assert.equal(v.json.user.joinDate, '2026-07-01', 'kept, not replaced by the sign-up day');
    assert.equal(v.json.user.internshipEnd, '2026-12-31');
    assert.equal(v.json.user.joinDateConfirmed, true);
  });
});

describe('employees who signed up before the join date was asked', () => {
  test('confirm it once after signing in; after that only HR can change it', async () => {
    const e = 'legacy@test.lk';
    await t.services.users.createUser({
      ...body(e),
      role: 'employee',
      status: 'active',
      employmentType: 'intern',
    });
    const session = await login(e);
    assert.equal(session.user.joinDateConfirmed, false, 'the app will ask them');

    const set = await call('POST', '/api/me/join-date', {
      token: session.token,
      body: { joinDate: '2026-06-15' },
    });
    assert.equal(set.status, 200, JSON.stringify(set.json));
    assert.equal(set.json.user.joinDate, '2026-06-15');
    assert.equal(set.json.user.internshipEnd, '2026-12-14');

    const again = await call('POST', '/api/me/join-date', {
      token: session.token,
      body: { joinDate: '2026-01-01' },
    });
    assert.equal(again.status, 409);
    assert.equal(again.json.error.code, 'JOIN_DATE_SET');
  });
});

describe('days before the company started using the app', () => {
  test('are not absent and not unpaid; tracking starts on the chosen day', async () => {
    await t.services.settings.update({ trackingStartDate: '2026-11-16' });
    const session = await login('old.intern@test.lk');
    const month = await call('GET', '/api/me/attendance?month=2026-11', { token: session.token });
    const byDate = Object.fromEntries(month.json.days.map((d) => [d.date, d.status]));
    assert.equal(byDate['2026-11-13'], 'before_app', 'a Friday before the app');
    assert.equal(byDate['2026-11-14'], 'weekend');
    assert.equal(byDate['2026-11-16'], 'absent', 'tracked from the start date');
    assert.equal(month.json.summary.absent, 1);
    assert.equal(month.json.summary.beforeApp, 10, '2-13 Nov working days');
  });
});
