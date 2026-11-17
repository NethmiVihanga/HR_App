import assert from 'node:assert/strict';
import { once } from 'node:events';
import { after, before, describe, test } from 'node:test';
import WebSocket from 'ws';

import { startTestServer } from './helpers.js';

let t;
let base;
let call;
let services;
const setLocal = (date, hhmm) => t.clock.setLocal(date, hhmm);

before(async () => {
  t = await startTestServer();
  ({ base, call, services } = t);
  // This suite's figures were written with a 15-minute grace period; the
  // company default (late after 9:00 sharp) is covered in late.test.js.
  await services.settings.update({ graceMinutes: 15 });
  await services.users.createUser({
    fullName: 'Asha Admin',
    email: 'admin@i4matrix.com',
    password: 'admin1234',
    role: 'admin',
    status: 'active',
    department: 'Human Resources',
    joinDate: '2026-01-01',
  });
});

after(() => t.close());

describe('i4MatrixHR — a month in the life of an employee', () => {
  let admin;
  let jane;
  let janeId;

  test('registration emails a code; verifying it activates the account (no HR approval)', async () => {
    const reg = await call('POST', '/api/auth/register', {
      body: {
        fullName: 'Jane Perera',
        email: 'Jane@Example.com',
        password: 'secure123',
        phone: '077 123 4567',
        department: 'Mobile App Development',
        joinDate: '2026-11-02',
      },
    });
    assert.equal(reg.status, 201);
    assert.equal(reg.json.user.status, 'pending');
    assert.equal(reg.json.user.emailVerified, false);
    assert.equal(reg.json.user.phone, '+94771234567', 'stored in international format');
    assert.equal(reg.json.token, undefined, 'no session before verification');
    janeId = reg.json.user.id;

    const code = t.lastCode('jane@example.com');
    assert.match(code, /^\d{6}$/, 'a 6-digit code was emailed');

    const early = await call('POST', '/api/auth/login', { body: { email: 'jane@example.com', password: 'secure123' } });
    assert.equal(early.status, 403);
    assert.equal(early.json.error.code, 'EMAIL_NOT_VERIFIED');

    const verify = await call('POST', '/api/auth/verify-email', { body: { email: 'jane@example.com', code } });
    assert.equal(verify.status, 200);
    assert.equal(verify.json.user.emailVerified, true);
    assert.equal(verify.json.user.status, 'active', 'active as soon as the email is verified');
    assert.equal(verify.json.user.joinDate, '2026-11-02', 'the join date they entered at sign-up');
    assert.equal(verify.json.user.joinDateConfirmed, true);
    const notice = t.mailsTo('admin@i4matrix.com').find((m) => /joined/.test(m.subject));
    assert.ok(notice, 'admins are told');
    assert.match(notice.subject, /Jane Perera/);

    const login = await call('POST', '/api/auth/login', { body: { email: 'jane@example.com', password: 'secure123' } });
    assert.equal(login.status, 200, 'signs in straight away');
    assert.ok(login.json.token);
  });

  test('duplicate emails and weak input are rejected', async () => {
    const dup = await call('POST', '/api/auth/register', {
      body: {
        fullName: 'Jane Again',
        email: 'JANE@example.com',
        password: 'secure123',
        phone: '0771234567',
        department: 'Other',
        joinDate: '2026-11-02',
      },
    });
    assert.equal(dup.status, 409);
    const bad = await call('POST', '/api/auth/register', {
      body: { fullName: 'J', email: 'nope', password: 'short' },
    });
    assert.equal(bad.status, 422);
  });

  test('admin fills in the job details and salary', async () => {
    const login = await call('POST', '/api/auth/login', {
      body: { email: 'admin@i4matrix.com', password: 'admin1234' },
    });
    assert.equal(login.status, 200);
    admin = login.json.token;

    const active = await call('GET', '/api/admin/employees?status=active', { token: admin });
    assert.ok(active.json.employees.some((e) => e.id === janeId), 'already listed as active');

    const update = await call('PATCH', `/api/admin/employees/${janeId}`, {
      token: admin,
      body: {
        department: 'Mobile App Development',
        designation: 'Flutter Developer',
        joinDate: '2026-11-02',
        basicSalary: 100000,
        allowance: 10000,
      },
    });
    assert.equal(update.status, 200);
    assert.equal(update.json.employee.basicSalary, 100000);

    const janeLogin = await call('POST', '/api/auth/login', {
      body: { email: 'jane@example.com', password: 'secure123' },
    });
    assert.equal(janeLogin.status, 200);
    jane = janeLogin.json.token;
  });

  test('employees cannot reach admin endpoints', async () => {
    const res = await call('GET', '/api/admin/dashboard', { token: jane });
    assert.equal(res.status, 403);
  });

  test('check-in records the time and blocks a second check-in', async () => {
    setLocal('2026-11-16', '09:05');
    const first = await call('POST', '/api/me/attendance/check-in', { token: jane });
    assert.equal(first.status, 200);
    assert.equal(first.json.today.checkIn, '09:05');
    assert.equal(first.json.today.status, 'present', '09:05 is within the 15-minute grace period set for this suite');

    const again = await call('POST', '/api/me/attendance/check-in', { token: jane });
    assert.equal(again.status, 409);
    assert.equal(again.json.error.code, 'ALREADY_CHECKED_IN');
  });

  test('admin corrects past days, approves leave and adds a holiday', async () => {
    const put = (date, body) =>
      call('PUT', `/api/admin/attendance/${janeId}/${date}`, { token: admin, body });
    assert.equal((await put('2026-11-02', { checkIn: '09:00', checkOut: '17:00' })).json.day.status, 'present');
    assert.equal((await put('2026-11-03', { checkIn: '09:40', checkOut: '17:00' })).json.day.status, 'late');
    assert.equal((await put('2026-11-20', { checkIn: '09:00' })).status, 422, 'no future attendance');

    const apply = await call('POST', '/api/me/leaves', {
      token: jane,
      body: { type: 'annual', startDate: '2026-11-04', endDate: '2026-11-05', reason: 'Family event' },
    });
    assert.equal(apply.status, 201);
    assert.equal(apply.json.leave.days, 2);

    const overlap = await call('POST', '/api/me/leaves', {
      token: jane,
      body: { type: 'casual', startDate: '2026-11-05', endDate: '2026-11-05', reason: 'Overlap' },
    });
    assert.equal(overlap.status, 409);

    const approve = await call('POST', `/api/admin/leaves/${apply.json.leave.id}/approve`, {
      token: admin,
      body: {},
    });
    assert.equal(approve.json.leave.status, 'approved');

    const holiday = await call('POST', '/api/admin/holidays', {
      token: admin,
      body: { date: '2026-11-06', name: 'Test Holiday' },
    });
    assert.equal(holiday.status, 201);
  });

  test('check-out computes worked time and overtime', async () => {
    setLocal('2026-11-16', '18:30');
    const out = await call('POST', '/api/me/attendance/check-out', { token: jane });
    assert.equal(out.status, 200);
    assert.equal(out.json.today.workedMinutes, 565);
    assert.equal(out.json.today.overtimeMinutes, 85);
  });

  test('the month calendar derives absences automatically', async () => {
    const { json } = await call('GET', '/api/me/attendance?month=2026-11', { token: jane });
    const status = Object.fromEntries(json.days.map((d) => [d.date.slice(8), d.status]));
    assert.equal(status['01'], 'not_employed');
    assert.equal(status['02'], 'present');
    assert.equal(status['03'], 'late');
    assert.equal(status['04'], 'leave');
    assert.equal(status['05'], 'leave');
    assert.equal(status['06'], 'holiday');
    assert.equal(status['07'], 'weekend');
    for (const d of ['09', '10', '11', '12', '13']) assert.equal(status[d], 'absent', `Nov ${d}`);
    assert.equal(status['16'], 'present');
    assert.equal(status['17'], 'upcoming');
    assert.deepEqual(
      { present: json.summary.present, late: json.summary.late, absent: json.summary.absent, leave: json.summary.leave },
      { present: 3, late: 1, absent: 5, leave: 2 },
    );
  });

  test('admin attendance board and dashboard reflect today', async () => {
    const board = await call('GET', '/api/admin/attendance?date=2026-11-16', { token: admin });
    assert.equal(board.json.rows.length, 1);
    assert.equal(board.json.rows[0].status, 'present');

    const dash = await call('GET', '/api/admin/dashboard', { token: admin });
    assert.equal(dash.status, 200);
    assert.equal(dash.json.counts.employees, 1);
    assert.equal(dash.json.counts.present, 1);
    assert.equal(dash.json.trend.length, 7);
  });

  test('payroll: generate → adjust → publish', async () => {
    const gen = await call('POST', '/api/admin/payroll/2026-11/generate', { token: admin });
    assert.equal(gen.status, 200);
    assert.equal(gen.json.status, 'draft');
    const slip = gen.json.payslips[0];
    assert.equal(slip.inputs.workingDays, 20, '21 weekdays minus the holiday');
    assert.equal(slip.inputs.unpaidDays, 5);
    assert.equal(slip.deductions.noPay, 25000);
    assert.equal(slip.earnings.overtime, 1328.13);
    assert.equal(slip.netPay, 80328.13);

    const hidden = await call('GET', '/api/me/payslips', { token: jane });
    assert.deepEqual(hidden.json.payslips, [], 'drafts are invisible to employees');

    const adj = await call('PATCH', `/api/admin/payroll/2026-11/${janeId}`, {
      token: admin,
      body: { bonus: 5000, otherDeduction: 0, note: 'Project bonus' },
    });
    assert.equal(adj.json.payslip.netPay, 85328.13);

    const pub = await call('POST', '/api/admin/payroll/2026-11/publish', { token: admin });
    assert.equal(pub.json.status, 'published');

    const mine = await call('GET', '/api/me/payslips/2026-11', { token: jane });
    assert.equal(mine.json.payslip.netPay, 85328.13);

    const again = await call('POST', '/api/admin/payroll/2026-11/generate', { token: admin });
    assert.equal(again.status, 409);
  });

  test('employee dashboard summarises everything', async () => {
    const { status, json } = await call('GET', '/api/me/dashboard', { token: jane });
    assert.equal(status, 200);
    assert.equal(json.today.status, 'present');
    assert.equal(json.leaveBalance.annual.used, 2);
    assert.equal(json.leaveBalance.annual.remaining, 12);
    assert.equal(json.latestPayslip.month, '2026-11');
  });

  test('live updates reach the admin when an employee acts', async () => {
    const ws = new WebSocket(`${base.replace('http', 'ws')}/ws?token=${admin}`);
    const messages = [];
    ws.on('message', (m) => messages.push(JSON.parse(m)));
    await once(ws, 'open');
    await new Promise((r) => setTimeout(r, 50));

    await call('POST', '/api/me/leaves', {
      token: jane,
      body: { type: 'sick', startDate: '2026-11-18', endDate: '2026-11-18', reason: 'Doctor visit' },
    });
    await new Promise((r) => setTimeout(r, 100));
    ws.close();
    assert.ok(messages.some((m) => m.type === 'hello'));
    assert.ok(messages.some((m) => m.type === 'leave' && m.userId === janeId));
  });

  test('websocket refuses bad tokens', async () => {
    const ws = new WebSocket(`${base.replace('http', 'ws')}/ws?token=nope`);
    const [err] = await once(ws, 'error');
    assert.match(err.message, /401/);
  });
});
