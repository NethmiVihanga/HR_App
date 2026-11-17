import { StoreConflictError } from '../db/errors.js';
import { AppError } from '../utils/app-error.js';
import { addDays, eachDay, fromMinutes, monthRange, toMinutes, zonedNow } from '../utils/dates.js';
import { isWorkingDay } from './calendar.service.js';
import { isTracked, toDirectoryEntry } from './users.service.js';

/**
 * attendance/{userId}_{date} → { userId, date, checkIn, checkOut, status, workedMinutes,
 *                                overtimeMinutes, source, note }
 *
 * Only *presence* is stored. Absent days are derived: a working day (not a
 * weekend or company holiday) on or after the join date with no check-in and no
 * approved leave is "absent" once the working day is over.
 */
const recordId = (userId, date) => `${userId}_${date}`;

export const lateStatus = (checkIn, s) =>
  toMinutes(checkIn) > toMinutes(s.workStart) + s.graceMinutes ? 'late' : 'present';

export function workTimes(checkIn, checkOut, s, workingDay) {
  if (!checkOut) return { workedMinutes: null, overtimeMinutes: 0 };
  const worked = Math.max(0, toMinutes(checkOut) - toMinutes(checkIn));
  // Every minute worked on a weekend/holiday counts as overtime.
  const overtime = workingDay ? Math.max(0, worked - s.standardHours * 60) : worked;
  return { workedMinutes: worked, overtimeMinutes: overtime };
}

const joinDateOf = (user) => user.joinDate ?? user.createdAt?.slice(0, 10) ?? null;

/** Status of one employee on one date. */
export function resolveDay(date, user, ctx) {
  const { s, holidays, today, minutes, record, leaves } = ctx;
  const working = isWorkingDay(date, s, holidays);
  const leave = leaves.find((l) => l.startDate <= date && date <= l.endDate);
  const day = {
    date,
    working,
    status: 'absent',
    checkIn: record?.checkIn ?? null,
    checkOut: record?.checkOut ?? null,
    workedMinutes: record?.workedMinutes ?? null,
    overtimeMinutes: record?.overtimeMinutes ?? 0,
    holidayName: holidays.get(date) ?? null,
    leaveType: null,
    note: record?.note ?? null,
  };
  const joinDate = joinDateOf(user);

  if (joinDate && date < joinDate) day.status = 'not_employed';
  else if (record) day.status = record.status;
  else if (s.trackingStartDate && date < s.trackingStartDate) {
    // Before the company started using the app: no records exist, so the day
    // is neither absent nor unpaid.
    day.status = working ? 'before_app' : day.holidayName ? 'holiday' : 'weekend';
  }
  else if (!working) day.status = day.holidayName ? 'holiday' : 'weekend';
  else if (leave) {
    day.status = 'leave';
    day.leaveType = leave.type;
  } else if (date > today) day.status = 'upcoming';
  else if (date === today && minutes < toMinutes(s.workEnd)) day.status = 'not_checked_in';
  return day;
}

export function summarize(days, today) {
  const sum = {
    workingDays: 0,
    workingDaysSoFar: 0,
    present: 0,
    late: 0,
    absent: 0,
    leave: 0,
    unpaidLeave: 0,
    notEmployed: 0,
    beforeApp: 0,
    workedMinutes: 0,
    overtimeMinutes: 0,
  };
  for (const d of days) {
    if (d.working) {
      sum.workingDays++;
      if (d.date <= today) sum.workingDaysSoFar++;
    }
    if (d.status === 'present' || d.status === 'late') {
      sum.present++;
      if (d.status === 'late') sum.late++;
      sum.workedMinutes += d.workedMinutes ?? 0;
      sum.overtimeMinutes += d.overtimeMinutes ?? 0;
    } else if (d.status === 'absent') sum.absent++;
    else if (d.status === 'leave' && d.date <= today) {
      sum.leave++;
      if (d.leaveType === 'unpaid') sum.unpaidLeave++;
    } else if (d.status === 'not_employed' && d.working) sum.notEmployed++;
    else if (d.status === 'before_app') sum.beforeApp++;
  }
  return sum;
}

function countRows(rows) {
  const counts = { present: 0, late: 0, absent: 0, notCheckedIn: 0, onLeave: 0, total: rows.length };
  for (const r of rows) {
    if (r.status === 'present') counts.present++;
    if (r.status === 'late') {
      counts.present++;
      counts.late++;
    }
    if (r.status === 'absent') counts.absent++;
    if (r.status === 'not_checked_in') counts.notCheckedIn++;
    if (r.status === 'leave') counts.onLeave++;
  }
  return counts;
}

export function createAttendanceService({ store, settings, holidays, users, hub, clock }) {
  async function now() {
    const s = await settings.get();
    const { date, minutes } = zonedNow(s.timezone, clock());
    return { s, today: date, minutes };
  }

  function assertTracked(user) {
    if (!isTracked(user)) {
      throw AppError.forbidden('Attendance is only tracked for active employees.', 'NOT_TRACKED');
    }
  }

  const approvedLeavesOf = async (userId) =>
    (await store.find('leaves', [['userId', '==', userId]])).filter((l) => l.status === 'approved');

  /** Day-by-day statuses for one employee over a date range. */
  async function userDays(user, start, end) {
    const base = await now();
    const [records, leaves, hol] = await Promise.all([
      store.findIdRange('attendance', recordId(user.id, start), recordId(user.id, end)),
      approvedLeavesOf(user.id),
      holidays.mapBetween(start, end),
    ]);
    const byDate = new Map(records.map((r) => [r.date, r]));
    const days = eachDay(start, end).map((date) =>
      resolveDay(date, user, { ...base, holidays: hol, record: byDate.get(date), leaves }),
    );
    return { days, today: base.today };
  }

  async function checkIn(user) {
    assertTracked(user);
    const { s, today, minutes } = await now();
    const time = fromMinutes(minutes);
    const id = recordId(user.id, today);
    try {
      await store.create('attendance', id, {
        userId: user.id,
        date: today,
        checkIn: time,
        checkOut: null,
        status: lateStatus(time, s),
        workedMinutes: null,
        overtimeMinutes: 0,
        source: 'self',
        note: null,
        updatedAt: clock().toISOString(),
      });
    } catch (err) {
      if (!(err instanceof StoreConflictError)) throw err;
      const existing = await store.get('attendance', id);
      throw AppError.conflict(`You already checked in today at ${existing.checkIn}.`, 'ALREADY_CHECKED_IN');
    }
    hub.publish('attendance', { userId: user.id });
    return todayFor(user);
  }

  async function checkOut(user) {
    assertTracked(user);
    const { s, today, minutes } = await now();
    const id = recordId(user.id, today);
    const record = await store.get('attendance', id);
    if (!record) throw AppError.conflict('You have not checked in today.', 'NOT_CHECKED_IN');
    if (record.checkOut) {
      throw AppError.conflict(`You already checked out today at ${record.checkOut}.`, 'ALREADY_CHECKED_OUT');
    }
    const time = fromMinutes(minutes);
    const working = isWorkingDay(today, s, await holidays.mapBetween(today, today));
    await store.update('attendance', id, {
      checkOut: time,
      ...workTimes(record.checkIn, time, s, working),
      updatedAt: clock().toISOString(),
    });
    hub.publish('attendance', { userId: user.id });
    return todayFor(user);
  }

  async function todayFor(user) {
    const { s, today } = await now();
    const { days } = await userDays(user, today, today);
    return { ...days[0], workStart: s.workStart, workEnd: s.workEnd };
  }

  async function monthView(userId, month) {
    const user = await users.mustGet(userId);
    const { start, end } = monthRange(month);
    const { days, today } = await userDays(user, start, end);
    return { month, today, days, summary: summarize(days, today) };
  }

  /** Every active employee's status on one date (admin attendance board). */
  async function dayView(date) {
    const base = await now();
    const [employees, records, leaves, hol] = await Promise.all([
      users.activeEmployees(),
      store.find('attendance', [['date', '==', date]]),
      store.find('leaves', [['status', '==', 'approved']]),
      holidays.mapBetween(date, date),
    ]);
    const byUser = new Map(records.map((r) => [r.userId, r]));
    const rows = employees
      .map((u) => ({
        employee: toDirectoryEntry(u),
        ...resolveDay(date, u, {
          ...base,
          holidays: hol,
          record: byUser.get(u.id),
          leaves: leaves.filter((l) => l.userId === u.id),
        }),
      }))
      .filter((r) => r.status !== 'not_employed');
    return {
      date,
      today: base.today,
      working: isWorkingDay(date, base.s, hol),
      holidayName: hol.get(date) ?? null,
      counts: countRows(rows),
      rows,
    };
  }

  /** Daily present/absent/leave counts for the last `n` days (dashboard chart). */
  async function trend(endDate, n) {
    const start = addDays(endDate, -(n - 1));
    const base = await now();
    const [employees, records, leaves, hol] = await Promise.all([
      users.activeEmployees(),
      store.find('attendance', [
        ['date', '>=', start],
        ['date', '<=', endDate],
      ]),
      store.find('leaves', [['status', '==', 'approved']]),
      holidays.mapBetween(start, endDate),
    ]);
    const recordByKey = new Map(records.map((r) => [`${r.userId}_${r.date}`, r]));
    return eachDay(start, endDate).map((date) => {
      const rows = employees
        .map((u) =>
          resolveDay(date, u, {
            ...base,
            holidays: hol,
            record: recordByKey.get(recordId(u.id, date)),
            leaves: leaves.filter((l) => l.userId === u.id),
          }),
        )
        .filter((r) => r.status !== 'not_employed');
      const c = countRows(rows);
      return {
        date,
        working: isWorkingDay(date, base.s, hol),
        present: c.present,
        absent: c.absent,
        onLeave: c.onLeave,
      };
    });
  }

  /** Admin correction: set times, or pass checkIn = null to remove the record (absent). */
  async function adminSet(userId, date, { checkIn, checkOut, note }) {
    const { s, today } = await now();
    if (date > today) throw AppError.validation('You cannot record attendance for a future date.');
    const user = await users.mustGet(userId);
    if (user.role !== 'employee') throw AppError.validation('Attendance is only tracked for employees.');
    const id = recordId(userId, date);

    if (!checkIn) {
      await store.delete('attendance', id);
    } else {
      if (checkOut && toMinutes(checkOut) < toMinutes(checkIn)) {
        throw AppError.validation('Check-out time must be after check-in time.');
      }
      const working = isWorkingDay(date, s, await holidays.mapBetween(date, date));
      await store.set('attendance', id, {
        userId,
        date,
        checkIn,
        checkOut: checkOut ?? null,
        status: lateStatus(checkIn, s),
        ...workTimes(checkIn, checkOut, s, working),
        source: 'admin',
        note: note ?? null,
        updatedAt: clock().toISOString(),
      });
    }
    hub.publish('attendance', { userId });
    const { days } = await userDays(user, date, date);
    return days[0];
  }

  /** Attendance figures that feed a payslip. */
  async function payrollInputs(user, month) {
    const { start, end } = monthRange(month);
    const { days, today } = await userDays(user, start, end);
    const sum = summarize(days, today);
    return {
      basicSalary: user.basicSalary ?? 0,
      allowance: user.allowance ?? 0,
      workingDays: sum.workingDays,
      presentDays: sum.present,
      lateDays: sum.late,
      absentDays: sum.absent,
      leaveDays: sum.leave,
      unpaidLeaveDays: sum.unpaidLeave,
      preJoinDays: sum.notEmployed,
      unpaidDays: sum.absent + sum.unpaidLeave + sum.notEmployed,
      overtimeMinutes: sum.overtimeMinutes,
    };
  }

  return { checkIn, checkOut, todayFor, monthView, dayView, trend, adminSet, payrollInputs };
}
