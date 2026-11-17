import { randomInt } from 'node:crypto';

import { sendQuietly } from '../mail/mailer.js';
import { letterReadyTemplate } from '../mail/templates.js';
import { AppError } from '../utils/app-error.js';
import { internshipEnd, isIntern } from './users.service.js';

const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const PREFIX = { appointment: 'AL', service: 'SL' };
export const LETTER_TITLES = { appointment: 'Appointment letter', service: 'Service letter' };

/**
 * Appointment and service letters.
 *
 * An employee fills a short form; the letter is issued straight away from
 * their HR record (name, ID, job, join date, pay) plus the company letterhead
 * in Settings. Everything a letter states is frozen in `snapshot`, so a
 * letter never changes after it is issued. The app renders it as a PDF.
 *
 * letters/{id} → { userId, type, refNo, purpose, addressedTo, nic, address,
 *                  issuedAt, snapshot: { employee, company } }
 */
export function createLettersService({ store, hub, clock, settings, users, mailer }) {
  const now = () => clock().toISOString();

  function refNo(type) {
    let code = '';
    for (let i = 0; i < 5; i++) code += CODE_ALPHABET[randomInt(CODE_ALPHABET.length)];
    return `I4M/${PREFIX[type]}/${clock().getUTCFullYear()}/${code}`;
  }

  async function request(actor, { type, purpose, addressedTo, nic, address }) {
    const user = await users.mustGet(actor.id);
    if (user.status !== 'active') {
      throw AppError.forbidden('Only active employees can request letters.', 'NOT_ACTIVE');
    }
    if (!user.joinDate) {
      throw AppError.validation('Your join date is not set yet. Ask HR to add it, then try again.');
    }
    const s = await settings.get();
    const intern = isIntern(user);
    const letter = {
      userId: user.id,
      type,
      refNo: refNo(type),
      purpose,
      addressedTo: addressedTo || 'To whom it may concern',
      nic: nic || null,
      address: address || null,
      issuedAt: now(),
      snapshot: {
        employee: {
          fullName: user.fullName,
          employeeCode: user.employeeCode,
          email: user.email,
          designation: user.designation || (intern ? 'Intern' : null),
          department: user.department ?? null,
          joinDate: user.joinDate,
          employmentType: intern ? 'intern' : 'permanent',
          internshipEnd: internshipEnd(user),
          status: user.status,
          // Pay appears only on a permanent employee's appointment letter.
          basicSalary: intern ? 0 : (user.basicSalary ?? 0),
          allowance: intern ? 0 : (user.allowance ?? 0),
        },
        company: {
          name: s.companyName,
          address: s.companyAddress,
          phone: s.companyPhone,
          email: s.companyEmail,
          website: s.companyWebsite,
          signatoryName: s.signatoryName,
          signatoryTitle: s.signatoryTitle,
          currency: s.currency,
          workStart: s.workStart,
          workEnd: s.workEnd,
          workingDays: s.workingDays,
        },
      },
    };
    const id = await store.create('letters', null, letter);
    hub.publish('letter', { userId: user.id });
    sendQuietly(mailer, {
      to: user.email,
      ...letterReadyTemplate({ name: user.fullName, title: LETTER_TITLES[type], refNo: letter.refNo }),
    });
    return { id, ...letter };
  }

  const newestFirst = (a, b) => b.issuedAt.localeCompare(a.issuedAt);

  async function mine(userId) {
    return (await store.find('letters', [['userId', '==', userId]])).sort(newestFirst);
  }

  async function all() {
    return (await store.list('letters')).sort(newestFirst);
  }

  return { request, mine, all };
}
