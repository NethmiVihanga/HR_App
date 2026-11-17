import assert from 'node:assert/strict';
import { after, before, describe, test } from 'node:test';

import { startTestServer } from './helpers.js';

let t;
let call;

before(async () => {
  t = await startTestServer();
  call = t.call;
});

after(() => t.close());

const MIN = 60_000;
const person = (email, extra = {}) => ({
  fullName: 'Nuwan Bandara',
  email,
  password: 'secure123',
  phone: '+94 71 234 5678',
  department: 'Mobile App Development',
  joinDate: '2026-10-01',
  ...extra,
});

/** An active, verified employee created directly (as HR would). */
async function employee(email, password = 'secure123') {
  await t.services.users.createUser({
    fullName: 'Test Person',
    email,
    password,
    role: 'employee',
    status: 'active',
    department: 'Other',
    joinDate: '2026-01-01',
  });
}

describe('registration input', () => {
  test('rejects invalid and non-mobile phone numbers', async () => {
    for (const phone of ['12345', '0771234', '011 234 5678', 'call me']) {
      const res = await call('POST', '/api/auth/register', { body: person(`p${phone.length}@test.lk`, { phone }) });
      assert.equal(res.status, 422, phone);
      assert.match(res.json.error.message, /valid mobile number/);
    }
  });

  test('accepts local and international mobile formats', async () => {
    const res = await call('POST', '/api/auth/register', { body: person('formats@test.lk', { phone: '0712345678' }) });
    assert.equal(res.status, 201);
    assert.equal(res.json.user.phone, '+94712345678');
  });

  test('rejects email domains that cannot receive mail', async () => {
    const res = await call('POST', '/api/auth/register', { body: person('someone@typo.invalid') });
    assert.equal(res.status, 422);
    assert.match(res.json.error.message, /can't receive mail/);
    assert.equal(t.mailsTo('someone@typo.invalid').length, 0);
  });
});

describe('email verification codes', () => {
  const email = 'codes@test.lk';

  test('wrong codes count down, then lock the code', async () => {
    await call('POST', '/api/auth/register', { body: person(email) });
    const right = t.lastCode(email);
    const wrong = right === '000000' ? '111111' : '000000';

    const first = await call('POST', '/api/auth/verify-email', { body: { email, code: wrong } });
    assert.equal(first.status, 400);
    assert.match(first.json.error.message, /4 attempts left/);
    for (let i = 0; i < 4; i++) await call('POST', '/api/auth/verify-email', { body: { email, code: wrong } });

    const locked = await call('POST', '/api/auth/verify-email', { body: { email, code: right } });
    assert.equal(locked.status, 429, 'even the right code is refused after 5 misses');
  });

  test('resend has a cooldown and issues a fresh code', async () => {
    const tooSoon = await call('POST', '/api/auth/resend-verification', { body: { email } });
    assert.equal(tooSoon.status, 429);
    assert.equal(tooSoon.json.error.code, 'CODE_COOLDOWN');

    t.clock.advance(61_000);
    const again = await call('POST', '/api/auth/resend-verification', { body: { email } });
    assert.equal(again.status, 200);
    const ok = await call('POST', '/api/auth/verify-email', { body: { email, code: t.lastCode(email) } });
    assert.equal(ok.status, 200);
  });

  test('after verifying, a repeat verify or resend says "already verified" (e.g. the phone timed out)', async () => {
    const again = await call('POST', '/api/auth/verify-email', { body: { email, code: '123456' } });
    assert.equal(again.status, 409);
    assert.equal(again.json.error.code, 'ALREADY_VERIFIED');
    const resend = await call('POST', '/api/auth/resend-verification', { body: { email } });
    assert.equal(resend.json.error.code, 'ALREADY_VERIFIED');
    const login = await call('POST', '/api/auth/login', { body: { email, password: 'secure123' } });
    assert.equal(login.status, 200, 'and they can sign in');
  });

  test('accounts verified while approval still existed sign straight in and become active', async () => {
    const e = 'waited@test.lk';
    await t.services.users.createUser({ ...person(e), role: 'employee', status: 'pending', emailVerified: true });
    const login = await call('POST', '/api/auth/login', { body: { email: e, password: 'secure123' } });
    assert.equal(login.status, 200);
    assert.equal(login.json.user.status, 'active');
    assert.ok(login.json.user.joinDate);
  });

  test('codes expire after 10 minutes', async () => {
    const e = 'expiry@test.lk';
    await call('POST', '/api/auth/register', { body: person(e) });
    t.clock.advance(11 * MIN);
    const res = await call('POST', '/api/auth/verify-email', { body: { email: e, code: t.lastCode(e) } });
    assert.equal(res.status, 400);
    assert.equal(res.json.error.code, 'CODE_EXPIRED');
  });

  test('an address that was never verified can be registered again by its owner', async () => {
    const res = await call('POST', '/api/auth/register', { body: person('expiry@test.lk', { fullName: 'Real Owner' }) });
    assert.equal(res.status, 201);
    assert.equal(res.json.user.fullName, 'Real Owner');
  });
});

describe('forgot password', () => {
  const email = 'forgot@test.lk';
  let oldToken;

  test('unknown emails get the same answer and no email', async () => {
    const res = await call('POST', '/api/auth/forgot-password', { body: { email: 'nobody@test.lk' } });
    assert.equal(res.status, 200);
    assert.equal(t.mailsTo('nobody@test.lk').length, 0);
  });

  test('a code resets the password and signs out every device', async () => {
    await employee(email, 'oldpass123');
    oldToken = (await call('POST', '/api/auth/login', { body: { email, password: 'oldpass123' } })).json.token;
    assert.ok(oldToken);

    t.clock.advance(2000);
    const forgot = await call('POST', '/api/auth/forgot-password', { body: { email } });
    assert.equal(forgot.status, 200);
    const code = t.lastCode(email);
    assert.match(t.mailsTo(email).at(-1).subject, /password reset code/);

    const bad = await call('POST', '/api/auth/reset-password', {
      body: { email, code: code === '123456' ? '654321' : '123456', newPassword: 'newpass456' },
    });
    assert.equal(bad.status, 400);

    const reset = await call('POST', '/api/auth/reset-password', { body: { email, code, newPassword: 'newpass456' } });
    assert.equal(reset.status, 200);
    assert.match(t.mailsTo(email).at(-1).subject, /password was changed/);

    assert.equal((await call('GET', '/api/auth/me', { token: oldToken })).status, 401, 'old sessions are revoked');
    assert.equal((await call('POST', '/api/auth/login', { body: { email, password: 'oldpass123' } })).status, 401);
    assert.equal((await call('POST', '/api/auth/login', { body: { email, password: 'newpass456' } })).status, 200);
  });

  test('a code works only once', async () => {
    t.clock.advance(61_000);
    await call('POST', '/api/auth/forgot-password', { body: { email } });
    const code = t.lastCode(email);
    assert.equal((await call('POST', '/api/auth/reset-password', { body: { email, code, newPassword: 'third789x' } })).status, 200);
    assert.equal((await call('POST', '/api/auth/reset-password', { body: { email, code, newPassword: 'fourth789x' } })).status, 400);
  });
});

describe('sign-in protection', () => {
  test('every sign-in emails the owner with device details', async () => {
    const email = 'alerts@test.lk';
    await employee(email);
    const res = await call('POST', '/api/auth/login', {
      body: { email, password: 'secure123' },
      headers: { 'X-Client': 'i4MatrixHR app · Android' },
    });
    assert.equal(res.status, 200);
    await new Promise((r) => setTimeout(r, 20));
    const alert = t.mailsTo(email).at(-1);
    assert.match(alert.subject, /New sign-in/);
    assert.match(alert.text, /i4MatrixHR app · Android/);
  });

  test('5 wrong passwords lock the account for 15 minutes and email the owner', async () => {
    const email = 'locked@test.lk';
    await employee(email);
    for (let i = 0; i < 5; i++) {
      assert.equal((await call('POST', '/api/auth/login', { body: { email, password: 'wrong-guess1' } })).status, 401);
    }
    const locked = await call('POST', '/api/auth/login', { body: { email, password: 'secure123' } });
    assert.equal(locked.status, 429);
    assert.equal(locked.json.error.code, 'ACCOUNT_LOCKED');
    await new Promise((r) => setTimeout(r, 20));
    assert.match(t.mailsTo(email).at(-1).subject, /blocked/);

    t.clock.advance(16 * MIN);
    assert.equal((await call('POST', '/api/auth/login', { body: { email, password: 'secure123' } })).status, 200);
  });

  test('changing your password keeps this device signed in and signs out the others', async () => {
    const email = 'change@test.lk';
    await employee(email);
    const phone = (await call('POST', '/api/auth/login', { body: { email, password: 'secure123' } })).json.token;
    const laptop = (await call('POST', '/api/auth/login', { body: { email, password: 'secure123' } })).json.token;

    t.clock.advance(2000);
    const res = await call('POST', '/api/me/change-password', {
      token: phone,
      body: { currentPassword: 'secure123', newPassword: 'evenbetter1' },
    });
    assert.equal(res.status, 200);
    assert.equal((await call('GET', '/api/auth/me', { token: res.json.token })).status, 200, 'new token works');
    assert.equal((await call('GET', '/api/auth/me', { token: laptop })).status, 401, 'other device signed out');
  });
});

describe('role-based sign-up (employee or admin)', () => {
  test('signing up as an admin needs the company admin code', async () => {
    const e = 'new.admin@test.lk';
    const wrong = await call('POST', '/api/auth/register', { body: person(e, { role: 'admin', adminCode: 'guess' }) });
    assert.equal(wrong.status, 403);
    assert.equal(wrong.json.error.code, 'INVALID_ADMIN_CODE');
    assert.equal(t.mailsTo(e).length, 0, 'no code is emailed for a refused sign-up');

    const ok = await call('POST', '/api/auth/register', {
      body: person(e, { role: 'admin', adminCode: 'TEST-ADMIN-CODE' }),
    });
    assert.equal(ok.status, 201);
    const verified = await call('POST', '/api/auth/verify-email', { body: { email: e, code: t.lastCode(e) } });
    assert.equal(verified.json.user.role, 'admin');
    assert.equal(verified.json.user.status, 'active');

    const login = await call('POST', '/api/auth/login', { body: { email: e, password: 'secure123' } });
    const dash = await call('GET', '/api/admin/dashboard', { token: login.json.token });
    assert.equal(dash.status, 200, 'the new admin opens the admin side');
  });

  test('without a role, sign-up creates an employee', async () => {
    const e = 'plain.employee@test.lk';
    const res = await call('POST', '/api/auth/register', { body: person(e) });
    assert.equal(res.json.user.role, 'employee');
  });

  test('admin sign-up can be turned off', async () => {
    const off = await startTestServer({ adminSignupCode: null });
    try {
      const res = await off.call('POST', '/api/auth/register', {
        body: person('x.admin@test.lk', { role: 'admin', adminCode: 'anything' }),
      });
      assert.equal(res.status, 403);
      assert.equal(res.json.error.code, 'ADMIN_SIGNUP_OFF');
    } finally {
      off.close();
    }
  });
});
