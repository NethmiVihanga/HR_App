// Guided Gmail setup: asks for the sending Gmail address and its App Password,
// checks the login with Google, saves the settings to .env and sends a test
// email. The running backend restarts by itself when .env changes.
//   npm run setup-email
import fs from 'node:fs';
import path from 'node:path';
import readline from 'node:readline/promises';
import { fileURLToPath } from 'node:url';

import { createMailer } from '../src/mail/mailer.js';
import { verifyEmailTemplate } from '../src/mail/templates.js';

const ENV_FILE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../.env');
const SENDER_NAME = 'i4Matrix';

async function ask(question) {
  const rl = readline.createInterface({ input: process.stdin, output: process.stdout });
  const answer = await rl.question(question);
  rl.close();
  return answer.trim();
}

/** Reads a line without echoing it (shows • per character). */
function askHidden(question) {
  if (!process.stdin.isTTY) return ask(question);
  return new Promise((resolve) => {
    process.stdout.write(question);
    const stdin = process.stdin;
    stdin.setRawMode(true);
    stdin.setEncoding('utf8');
    stdin.resume();
    let value = '';
    const onData = (chunk) => {
      for (const c of chunk) {
        if (c === '\r' || c === '\n') {
          stdin.off('data', onData);
          stdin.setRawMode(false);
          stdin.pause();
          process.stdout.write('\n');
          return resolve(value);
        }
        if (c === '\u0003') {
          process.stdout.write('\n');
          process.exit(130);
        }
        if (c === '\u007f' || c === '\b') {
          if (value) {
            value = value.slice(0, -1);
            process.stdout.write('\b \b');
          }
          continue;
        }
        if (c >= ' ') {
          value += c;
          process.stdout.write('•');
        }
      }
    };
    stdin.on('data', onData);
  });
}

function saveEnv(values) {
  let text = fs.existsSync(ENV_FILE) ? fs.readFileSync(ENV_FILE, 'utf8') : '';
  for (const [key, raw] of Object.entries(values)) {
    const value = /[\s#"']/.test(raw) && key === 'SMTP_PASS' ? `"${raw}"` : raw;
    const line = `${key}=${value}`;
    const re = new RegExp(`^#?\\s*${key}=.*$`, 'm');
    text = re.test(text) ? text.replace(re, () => line) : `${text.replace(/\n?$/, '\n')}${line}\n`;
  }
  fs.writeFileSync(ENV_FILE, text);
}

console.log(`
i4MatrixHR — email setup
────────────────────────
Verification and password-reset codes will be sent from a Gmail account,
with "${SENDER_NAME}" as the sender name.

You need a Gmail App Password (not the normal Gmail password):
  1. Turn on 2-Step Verification: https://myaccount.google.com/signinoptions/twosv
  2. Create an App Password:      https://myaccount.google.com/apppasswords
     (name it "i4MatrixHR"; Google shows 16 letters)
`);

const user = (await ask('Gmail address that will send the emails: ')).toLowerCase();
if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(user)) {
  console.error('✗ That is not an email address.');
  process.exit(1);
}
const pass = (await askHidden('App Password (16 letters, hidden as you type or paste): ')).replace(/\s+/g, '');
if (pass.length < 8) {
  console.error('✗ That password is too short. Copy the 16-letter App Password from Google.');
  process.exit(1);
}

const config = {
  driver: 'smtp',
  host: 'smtp.gmail.com',
  port: 465,
  secure: true,
  user,
  pass,
  from: `${SENDER_NAME} <${user}>`,
};
const mailer = createMailer(config);

process.stdout.write('\nChecking the login with Gmail… ');
try {
  await mailer.verify();
  console.log('✓');
} catch (err) {
  console.log('✗');
  console.error(`  ${err.message}`);
  if (/535|Username and Password not accepted|Invalid login/i.test(err.message)) {
    console.error('  Gmail refused the login. Use an App Password from https://myaccount.google.com/apppasswords,');
    console.error('  not your normal password, and check the address is the account that created it.');
  }
  console.error('Nothing was changed. Run `npm run setup-email` again to retry.');
  process.exit(1);
}

saveEnv({
  MAIL_DRIVER: 'smtp',
  SMTP_HOST: config.host,
  SMTP_PORT: String(config.port),
  SMTP_SECURE: 'true',
  SMTP_USER: user,
  SMTP_PASS: pass,
  MAIL_FROM: config.from,
});
console.log('✓ Saved to backend/.env (the running backend restarts by itself)');

const to = (await ask(`Send a test email to [${user}]: `)) || user;
try {
  await mailer.send({
    to,
    ...verifyEmailTemplate({ name: 'there', code: '123456', minutes: 10 }),
    subject: 'i4MatrixHR test email — your email settings work',
  });
  console.log(`✓ Test email sent to ${to}. Check the inbox (and Spam the first time).`);
} catch (err) {
  console.error(`✗ Login worked but sending failed: ${err.message}`);
  process.exit(1);
}
