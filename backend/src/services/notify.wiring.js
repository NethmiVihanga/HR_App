import { inBackground } from '../utils/background.js';

/**
 * Who hears about what. Wraps the actions that matter so the right people get
 * an in-app notification and a phone push (sent in the background, so the
 * action itself never waits for it or fails because of it).
 *
 *   employee asks for leave        → HR admins
 *   HR approves / rejects leave    → that employee
 *   employee requests a letter     → HR admins, and the employee (ready)
 *   new employee verifies email    → HR admins
 *   payroll published              → each paid employee
 *   announcement posted            → everyone except the author
 *   holiday added                  → everyone
 *   HR corrects attendance         → that employee
 */
export function wireNotifications({ notifications: n, leave, letters, payroll, holidays, announcements, attendance, auth }) {
  const later = (fn) => void inBackground(fn, 'notify');
  const nice = (ymd) =>
    new Date(`${ymd}T00:00:00Z`).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', timeZone: 'UTC' });
  const range = (a, b) => (a === b ? nice(a) : `${nice(a)} - ${nice(b)}`);
  const leaveName = (type) => (type === 'unpaid' ? 'unpaid' : type);

  wrap(leave, 'apply', (l, [user]) =>
    n.toAdmins({
      type: 'leave',
      title: 'New leave request',
      body: `${user.fullName} asked for ${l.days} day${l.days === 1 ? '' : 's'} of ${leaveName(l.type)} leave (${range(l.startDate, l.endDate)}).`,
    }),
  );

  wrap(leave, 'review', (l) =>
    n.send([l.userId], {
      type: 'leave',
      title: l.status === 'approved' ? 'Leave approved' : 'Leave not approved',
      body:
        `Your ${leaveName(l.type)} leave for ${range(l.startDate, l.endDate)} was ${l.status === 'approved' ? 'approved' : 'rejected'}` +
        (l.reviewNote ? `: ${l.reviewNote}` : '.'),
    }),
  );

  const titles = { appointment: 'appointment letter', service: 'service letter' };
  wrap(letters, 'request', (l) => {
    const who = l.snapshot?.employee?.fullName ?? 'An employee';
    n.toAdmins({
      type: 'letter',
      title: 'Letter requested',
      body: `${who} got a ${titles[l.type]} for: ${l.purpose} (${l.refNo}).`,
    });
    n.send([l.userId], {
      type: 'letter',
      title: `Your ${titles[l.type]} is ready`,
      body: `Open Letters to view, share or print it (${l.refNo}).`,
    });
  });

  wrap(auth, 'verifyEmail', (u) =>
    n.toAdmins({
      type: 'employee',
      title: 'New employee joined',
      body: `${u.fullName} verified their email and joined${u.department ? ` ${u.department}` : ''}. Add their job title and salary in People.`,
    }),
  );

  wrap(payroll, 'publish', (run) =>
    n.send(
      (run.payslips ?? []).map((p) => p.userId),
      {
        type: 'payslip',
        title: 'Your payslip is ready',
        body: `Your payslip for ${new Date(`${run.month}-01T00:00:00Z`).toLocaleDateString('en-GB', { month: 'long', year: 'numeric', timeZone: 'UTC' })} has been published.`,
      },
    ),
  );

  wrap(announcements, 'create', (a, [author]) =>
    n.toEveryone({ type: 'announcement', title: a.title, body: a.body }, { except: author.id }),
  );

  wrap(holidays, 'add', (h) =>
    n.toEveryone({ type: 'holiday', title: 'New company holiday', body: `${h.name} on ${nice(h.date)}.` }),
  );

  wrap(holidays, 'addMany', (added) => {
    if (added.length === 0) return;
    n.toEveryone({
      type: 'holiday',
      title: 'Holidays added',
      body: `${added.length} full moon (Poya) holiday${added.length === 1 ? '' : 's'} added to the calendar.`,
    });
  });

  wrap(attendance, 'adminSet', (_day, [userId, date]) =>
    n.send([userId], {
      type: 'attendance',
      title: 'Attendance updated',
      body: `HR updated your attendance for ${nice(date)}.`,
    }),
  );

  /** Replace service[name] with a version that notifies after success. */
  function wrap(service, name, after) {
    const original = service[name];
    service[name] = async (...args) => {
      const result = await original(...args);
      later(() => after(result, args));
      return result;
    };
  }
}
