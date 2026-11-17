// Sends a sample verification email to check the SMTP settings in .env.
//   npm run test-email -- --to you@example.com
import { parseArgs } from 'node:util';

import { env } from '../src/config/env.js';
import { createMailer } from '../src/mail/mailer.js';
import { verifyEmailTemplate } from '../src/mail/templates.js';

const { values } = parseArgs({ options: { to: { type: 'string' } } });
if (!values.to) {
  console.error('Usage: npm run test-email -- --to you@example.com');
  process.exit(1);
}
if (env.mail.driver !== 'smtp') {
  console.error('✗ MAIL_DRIVER is not "smtp" in .env, so nothing would be sent. See .env.example.');
  process.exit(1);
}

const mailer = createMailer(env.mail);
try {
  await mailer.verify();
  console.log(`✓ Logged in to ${env.mail.host} as ${env.mail.user}`);
  await mailer.send({
    to: values.to,
    ...verifyEmailTemplate({ name: 'there', code: '123456', minutes: 10 }),
    subject: 'i4MatrixHR test email — your email settings work',
  });
  console.log(`✓ Test email sent to ${values.to} from ${env.mail.from}`);
} catch (err) {
  console.error(`✗ Could not send: ${err.message}`);
  if (/Username and Password not accepted|Invalid login|535/.test(err.message)) {
    console.error('  Gmail needs an App Password (not your normal password): https://myaccount.google.com/apppasswords');
  }
  process.exit(1);
}
