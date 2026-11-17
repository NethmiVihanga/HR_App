import path from 'node:path';
import { fileURLToPath } from 'node:url';
import nodemailer from 'nodemailer';

import { AppError } from '../utils/app-error.js';
import { inBackground } from '../utils/background.js';

const LOGO = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../assets/email-logo.png');
const logoAttachment = { filename: 'i4matrix.png', path: LOGO, cid: 'i4m-logo' };

/**
 * Sends email.
 *   smtp    → real delivery (Gmail, Outlook, Brevo, SES…)
 *   console → prints the message to the server log (development only)
 *   memory  → keeps messages in `sent` (tests)
 */
export function createMailer(config) {
  if (config.driver === 'smtp') {
    const transport = nodemailer.createTransport({
      host: config.host,
      port: config.port,
      secure: config.secure,
      auth: { user: config.user, pass: config.pass },
    });
    return {
      driver: 'smtp',
      verify: () => transport.verify(),
      async send({ to, subject, html, text }) {
        await transport.sendMail({ from: config.from, to, subject, html, text, attachments: [logoAttachment] });
      },
    };
  }
  return {
    driver: 'console',
    verify: async () => {},
    async send({ to, subject, text }) {
      console.log(`\n📧  Email to ${to} — ${subject}\n${text.replace(/^/gm, '    ')}\n`);
    },
  };
}

export function createMemoryMailer() {
  const sent = [];
  return { driver: 'memory', sent, verify: async () => {}, send: async (m) => void sent.push(m) };
}

/** Sends a message that the user is waiting for (e.g. a code). Failures are reported. */
export async function sendOrFail(mailer, message) {
  try {
    await mailer.send(message);
  } catch (err) {
    console.error('[mail] failed:', err.message);
    throw new AppError(
      503,
      'EMAIL_FAILED',
      "We couldn't send the email right now. Please try again in a few minutes.",
    );
  }
}

/** Sends a notification in the background; a failure never breaks the request. */
export function sendQuietly(mailer, message) {
  inBackground(() => mailer.send(message), 'mail');
}
