// End-to-end email delivery: the real nodemailer SMTP transport talks to a
// local SMTP server, exactly as it would to Gmail, and the emailed code is
// then used to verify the account.
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { after, before, describe, test } from 'node:test';

import { SMTPServer } from 'smtp-server';

import { createMailer } from '../src/mail/mailer.js';
import { startTestServer } from './helpers.js';

const USER = 'hr.i4matrix@example.com';
const PASS = 'abcd efgh ijkl mnop';
const inbox = [];
let smtp;
let smtpPort;

before(async () => {
  smtp = new SMTPServer({
    secure: false,
    allowInsecureAuth: true,
    disabledCommands: ['STARTTLS'],
    onAuth(auth, _session, cb) {
      if (auth.username === USER && auth.password === PASS) return cb(null, { user: USER });
      cb(Object.assign(new Error('Username and Password not accepted'), { responseCode: 535 }));
    },
    onData(stream, session, cb) {
      let raw = '';
      stream.setEncoding('utf8');
      stream.on('data', (chunk) => (raw += chunk));
      stream.on('end', () => {
        inbox.push({ to: session.envelope.rcptTo.map((r) => r.address), raw });
        cb();
      });
    },
  });
  smtp.listen(0, '127.0.0.1');
  await once(smtp.server, 'listening');
  smtpPort = smtp.server.address().port;
});

after(() => smtp.close());

const smtpMailer = (pass = PASS) =>
  createMailer({
    driver: 'smtp',
    host: '127.0.0.1',
    port: smtpPort,
    secure: false,
    user: USER,
    pass,
    from: `i4Matrix <${USER}>`,
  });

const header = (raw, name) => raw.match(new RegExp(`^${name}: (.+)$`, 'mi'))?.[1].trim();

describe('email over SMTP', () => {
  test('a new registration receives its code by email and can verify with it', async () => {
    const t = await startTestServer({ mailer: smtpMailer() });
    try {
      const email = 'new.joiner@example.com';
      const reg = await t.call('POST', '/api/auth/register', {
        body: {
          fullName: 'Nethmi Vihanga',
          email,
          password: 'secure123',
          phone: '077 123 4567',
          department: 'Mobile App Development',
          joinDate: '2026-11-03',
        },
      });
      assert.equal(reg.status, 201, JSON.stringify(reg.json));

      const mail = inbox.findLast((m) => m.to.includes(email));
      assert.ok(mail, 'the verification email reached the mail server');
      assert.equal(header(mail.raw, 'From'), `i4Matrix <${USER}>`);
      const code = header(mail.raw, 'Subject').match(/^(\d{6}) is your i4MatrixHR verification code$/)?.[1];
      assert.ok(code, `subject carries the code: ${header(mail.raw, 'Subject')}`);
      assert.match(mail.raw, /Content-ID: <i4m-logo>/, 'logo is embedded, not linked');
      assert.match(mail.raw, /Content-Type: text\/html/);

      const blocked = await t.call('POST', '/api/auth/login', { body: { email, password: 'secure123' } });
      assert.equal(blocked.status, 403, 'cannot sign in before verifying');

      const ok = await t.call('POST', '/api/auth/verify-email', { body: { email, code } });
      assert.equal(ok.status, 200, JSON.stringify(ok.json));
    } finally {
      t.close();
    }
  });

  test('forgot password emails a reset code that sets a new password', async () => {
    const t = await startTestServer({ mailer: smtpMailer() });
    try {
      const email = 'staff.member@example.com';
      await t.services.users.createUser({
        fullName: 'Staff Member',
        email,
        password: 'oldpass123',
        role: 'employee',
        status: 'active',
        department: 'Other',
        joinDate: '2026-01-01',
      });
      const res = await t.call('POST', '/api/auth/forgot-password', { body: { email } });
      assert.equal(res.status, 200);

      const mail = inbox.findLast((m) => m.to.includes(email));
      const code = header(mail.raw, 'Subject').match(/^(\d{6}) is your i4MatrixHR password reset code$/)?.[1];
      assert.ok(code);

      const reset = await t.call('POST', '/api/auth/reset-password', {
        body: { email, code, newPassword: 'newpass456' },
      });
      assert.equal(reset.status, 200, JSON.stringify(reset.json));
      const login = await t.call('POST', '/api/auth/login', { body: { email, password: 'newpass456' } });
      assert.equal(login.status, 200);
    } finally {
      t.close();
    }
  });

  test('a wrong app password is reported clearly instead of pretending the code was sent', async () => {
    const mailer = smtpMailer('wrong-password');
    await assert.rejects(mailer.verify(), /535|not accepted/i);

    const t = await startTestServer({ mailer });
    try {
      const res = await t.call('POST', '/api/auth/register', {
        body: {
          fullName: 'Someone Else',
          email: 'someone.else@example.com',
          password: 'secure123',
          phone: '0712345678',
          department: 'Other',
          joinDate: '2026-11-03',
        },
      });
      assert.equal(res.status, 503);
      assert.equal(res.json.error.code, 'EMAIL_FAILED');
    } finally {
      t.close();
    }
  });
});
