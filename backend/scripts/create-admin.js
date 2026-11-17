// Creates (or promotes) an admin account.
//
//   npm run create-admin -- --email hr@i4matrix.com --name "HR Admin"
//   npm run create-admin -- --email someone@i4matrix.com --password NewPass123   (promote + reset)
//
// Without --password a strong random password is generated and printed once.
import { randomBytes } from 'node:crypto';
import { parseArgs } from 'node:util';

import { env } from '../src/config/env.js';
import { createStore } from '../src/db/index.js';
import { createServices } from '../src/services/index.js';
import { resetPasswordSchema } from '../src/validation/schemas.js';

const { values } = parseArgs({
  options: {
    email: { type: 'string' },
    name: { type: 'string', default: 'HR Administrator' },
    password: { type: 'string' },
  },
});

if (!values.email) {
  console.error('Usage: npm run create-admin -- --email you@company.com [--name "Your Name"] [--password Secret123]');
  process.exit(1);
}

const email = values.email.trim().toLowerCase();
const password = values.password ?? `Hr${randomBytes(9).toString('base64url')}7`;
const check = resetPasswordSchema.safeParse({ password });
if (!check.success) {
  console.error(`✗ ${check.error.issues[0].message}`);
  process.exit(1);
}

const store = await createStore(env);
const { users, settings } = createServices({
  store,
  jwtSecret: env.jwtSecret,
  bcryptRounds: env.bcryptRounds,
});

const existing = await users.findByEmail(email);
if (existing) {
  await users.update({ id: 'create-admin-script' }, existing.id, { role: 'admin', status: 'active' });
  if (values.password) await users.setPassword(existing.id, password);
  console.log(`✓ ${email} is now an active admin.${values.password ? ' Password updated.' : ''}`);
} else {
  await users.createUser({
    fullName: values.name,
    email,
    password,
    role: 'admin',
    status: 'active',
    department: 'Human Resources',
    designation: 'HR Administrator',
    joinDate: await settings.today(),
  });
  console.log(`✓ Admin account created\n   Email:    ${email}\n   Password: ${password}`);
  if (!values.password) console.log('   (Change it after signing in: Profile → Change password.)');
}
process.exit(0);
