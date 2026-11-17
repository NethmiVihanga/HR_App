import { AppError } from '../utils/app-error.js';
import { zonedNow } from '../utils/dates.js';
import { countWorkingDays } from './calendar.service.js';
import { isTracked } from './users.service.js';

export const LEAVE_TYPES = ['annual', 'casual', 'sick', 'unpaid'];

const newestFirst = (a, b) => b.createdAt.localeCompare(a.createdAt);
const overlaps = (a, b) => a.startDate <= b.endDate && b.startDate <= a.endDate;

/** leaves/{id} → { userId, employee, type, startDate, endDate, days, reason, status, … } */
export function createLeaveService({ store, settings, holidays, hub, clock }) {
  const now = () => clock().toISOString();

  async function currentYear() {
    const s = await settings.get();
    return Number(zonedNow(s.timezone, clock()).date.slice(0, 4));
  }

  async function forUser(userId) {
    return (await store.find('leaves', [['userId', '==', userId]])).sort(newestFirst);
  }

  function balanceFrom(leaves, year, s) {
    const inYear = leaves.filter((l) => l.startDate.startsWith(`${year}-`));
    const sum = (type, status) =>
      inYear.filter((l) => l.type === type && l.status === status).reduce((n, l) => n + l.days, 0);
    return Object.fromEntries(
      Object.entries(s.leaveEntitlements).map(([type, entitled]) => {
        const used = sum(type, 'approved');
        const pending = sum(type, 'pending');
        return [type, { entitled, used, pending, remaining: Math.max(0, entitled - used - pending) }];
      }),
    );
  }

  async function balance(userId, year) {
    const [s, leaves] = await Promise.all([settings.get(), forUser(userId)]);
    return balanceFrom(leaves, year ?? (await currentYear()), s);
  }

  async function apply(user, { type, startDate, endDate, reason }) {
    if (!isTracked(user)) {
      throw AppError.forbidden('Leave is only available to active employees.', 'NOT_TRACKED');
    }
    if (endDate < startDate) throw AppError.validation('The end date must be on or after the start date.');
    if (startDate.slice(0, 4) !== endDate.slice(0, 4)) {
      throw AppError.validation('A leave request must start and end in the same year.');
    }

    const s = await settings.get();
    const days = countWorkingDays(startDate, endDate, s, await holidays.mapBetween(startDate, endDate));
    if (days === 0) throw AppError.validation('The selected dates have no working days.');

    const existing = await forUser(user.id);
    const clash = existing.some(
      (l) => ['pending', 'approved'].includes(l.status) && overlaps(l, { startDate, endDate }),
    );
    if (clash) {
      throw AppError.conflict('You already have a leave request covering some of these dates.', 'LEAVE_OVERLAP');
    }

    if (type !== 'unpaid') {
      const { remaining } = balanceFrom(existing, Number(startDate.slice(0, 4)), s)[type];
      if (days > remaining) {
        throw AppError.validation(
          `Not enough ${type} leave: you asked for ${days} day(s) but have ${remaining} left. ` +
            'You can request unpaid leave instead.',
        );
      }
    }

    const data = {
      userId: user.id,
      employee: {
        fullName: user.fullName,
        employeeCode: user.employeeCode,
        department: user.department ?? null,
      },
      type,
      startDate,
      endDate,
      days,
      reason,
      status: 'pending',
      reviewedBy: null,
      reviewNote: null,
      reviewedAt: null,
      createdAt: now(),
    };
    const id = await store.create('leaves', null, data);
    hub.publish('leave', { userId: user.id });
    return { id, ...data };
  }

  async function cancel(user, id) {
    const leave = await store.get('leaves', id);
    if (!leave || leave.userId !== user.id) throw AppError.notFound('Leave request not found.');
    if (leave.status !== 'pending') {
      throw AppError.conflict('Only pending requests can be cancelled.', 'NOT_PENDING');
    }
    await store.update('leaves', id, { status: 'cancelled', reviewedAt: now() });
    hub.publish('leave', { userId: user.id });
  }

  async function adminList(status) {
    const docs = status
      ? await store.find('leaves', [['status', '==', status]])
      : await store.list('leaves');
    return docs.sort(newestFirst);
  }

  async function review(actor, id, decision, note) {
    const leave = await store.get('leaves', id);
    if (!leave) throw AppError.notFound('Leave request not found.');
    if (leave.status !== 'pending') {
      throw AppError.conflict(`This request has already been ${leave.status}.`, 'NOT_PENDING');
    }
    const patch = {
      status: decision,
      reviewedBy: { id: actor.id, fullName: actor.fullName },
      reviewNote: note ?? null,
      reviewedAt: now(),
    };
    await store.update('leaves', id, patch);
    // An approved leave turns "absent" days into "leave" days on the calendar.
    hub.publish('leave', { userId: leave.userId });
    hub.publish('attendance', { userId: leave.userId });
    return { ...leave, ...patch };
  }

  return { forUser, balance, apply, cancel, adminList, review };
}
