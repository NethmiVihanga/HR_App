// Interns (unpaid, 6 months) and appointment / service letters.
import assert from 'node:assert/strict';
import { after, before, describe, test } from 'node:test';

import { startTestServer } from './helpers.js';

let t;
let call;
let admin;

const login = async (email, password = 'secure123') =>
  (await call('POST', '/api/auth/login', { body: { email, password } })).json.token;

/** Sign up through the app and verify the emailed code. */
async function signUp(email, extra = {}) {
  await call('POST', '/api/auth/register', {
    body: {
      fullName: 'Kavindi Perera',
      email,
      password: 'secure123',
      phone: '0771234567',
      department: 'Mobile App Development',
      joinDate: '2026-11-16',
      ...extra,
    },
  });
  const res = await call('POST', '/api/auth/verify-email', { body: { email, code: t.lastCode(email) } });
  return res.json.user;
}

before(async () => {
  t = await startTestServer({ start: '2026-11-16T05:00:00Z' });
  call = t.call;
  await t.services.users.createUser({
    fullName: 'HR Admin',
    email: 'hr@i4matrix.com',
    password: 'admin1234',
    role: 'admin',
    status: 'active',
    department: 'Human Resources',
  });
  admin = await login('hr@i4matrix.com', 'admin1234');
});

after(() => t.close());

describe('interns', () => {
  test('sign-up can choose intern; the internship lasts 6 months from joining', async () => {
    const intern = await signUp('intern@test.lk', { employmentType: 'intern' });
    assert.equal(intern.employmentType, 'intern');
    assert.equal(intern.joinDate, '2026-11-16');
    assert.equal(intern.internshipEnd, '2027-05-15');

    const permanent = await signUp('staff@test.lk');
    assert.equal(permanent.employmentType, 'permanent');
    assert.equal(permanent.internshipEnd, null);
  });

  test('interns are unpaid: payroll skips them and making someone an intern clears their pay', async () => {
    const staff = (await call('GET', '/api/admin/employees?q=staff@test.lk', { token: admin })).json.employees[0];
    await call('PATCH', `/api/admin/employees/${staff.id}`, {
      token: admin,
      body: { basicSalary: 90000, allowance: 5000 },
    });

    const run = await call('POST', '/api/admin/payroll/2026-11/generate', { token: admin });
    assert.equal(run.status, 200, JSON.stringify(run.json));
    const names = run.json.payslips.map((p) => p.employee.email);
    assert.ok(names.includes('staff@test.lk'), 'permanent staff are paid');
    assert.ok(!names.includes('intern@test.lk'), 'interns get no payslip');

    const changed = await call('PATCH', `/api/admin/employees/${staff.id}`, {
      token: admin,
      body: { employmentType: 'intern' },
    });
    assert.equal(changed.json.employee.basicSalary, 0);
    assert.equal(changed.json.employee.internshipEnd, '2027-05-15');
  });

  test('the dashboard counts internships ending within 30 days', async () => {
    const dash = await call('GET', '/api/admin/dashboard', { token: admin });
    assert.equal(dash.json.interns, 2);
    assert.equal(dash.json.internshipsEnding, 0, 'both started today');
  });
});

describe('appointment and service letters', () => {
  test('an employee fills the form and gets the letter straight away', async () => {
    const token = await login('intern@test.lk');
    const res = await call('POST', '/api/me/letters', {
      token,
      body: { type: 'service', purpose: 'Bank account', nic: '200012345678' },
    });
    assert.equal(res.status, 201, JSON.stringify(res.json));
    const l = res.json.letter;
    assert.match(l.refNo, /^I4M\/SL\/2026\/[A-Z2-9]{5}$/);
    assert.equal(l.addressedTo, 'To whom it may concern');
    assert.equal(l.snapshot.employee.employmentType, 'intern');
    assert.equal(l.snapshot.employee.designation, 'Intern');
    assert.equal(l.snapshot.employee.internshipEnd, '2027-05-15');
    assert.equal(l.snapshot.employee.basicSalary, 0);
    assert.equal(l.snapshot.company.name, 'i4Matrix');
    assert.ok(t.mailsTo('intern@test.lk').some((m) => /service letter is ready/.test(m.subject)));

    const mine = await call('GET', '/api/me/letters', { token });
    assert.deepEqual(mine.json.letters.map((x) => x.refNo), [l.refNo]);
  });

  test('a permanent employee\'s appointment letter carries their pay and the letterhead', async () => {
    await call('PUT', '/api/admin/settings', {
      token: admin,
      body: { companyAddress: 'No. 1, Galle Road, Colombo 03', signatoryName: 'Nadeesha Silva' },
    });
    const staff = await signUp('second@test.lk');
    await call('PATCH', `/api/admin/employees/${staff.id}`, {
      token: admin,
      body: { designation: 'Flutter Developer', basicSalary: 120000, allowance: 10000 },
    });
    const res = await call('POST', '/api/me/letters', {
      token: await login('second@test.lk'),
      body: { type: 'appointment', purpose: 'Visa application', addressedTo: 'The Visa Officer' },
    });
    const l = res.json.letter;
    assert.match(l.refNo, /^I4M\/AL\//);
    assert.equal(l.addressedTo, 'The Visa Officer');
    assert.equal(l.snapshot.employee.designation, 'Flutter Developer');
    assert.equal(l.snapshot.employee.basicSalary, 120000);
    assert.equal(l.snapshot.company.address, 'No. 1, Galle Road, Colombo 03');
    assert.equal(l.snapshot.company.signatoryName, 'Nadeesha Silva');
  });

  test('the form needs a purpose; admins see every letter', async () => {
    const token = await login('second@test.lk');
    const bad = await call('POST', '/api/me/letters', { token, body: { type: 'service', purpose: '' } });
    assert.equal(bad.status, 422);

    const all = await call('GET', '/api/admin/letters', { token: admin });
    assert.equal(all.json.letters.length, 2);
    const employeeView = await call('GET', '/api/admin/letters', { token });
    assert.equal(employeeView.status, 403);
  });
});
