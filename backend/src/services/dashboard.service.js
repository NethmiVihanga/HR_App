import { addDays, fromMinutes, toMinutes, zonedNow } from '../utils/dates.js';
import { internshipEnd, isIntern, isTracked } from './users.service.js';

export function createDashboardService({
  store,
  settings,
  attendance,
  onlineWork,
  leave,
  payroll,
  announcements,
  clock,
}) {
  async function admin() {
    const s = await settings.get();
    const { date: today, minutes } = zonedNow(s.timezone, clock());
    const month = today.slice(0, 7);

    const [allUsers, board, trend, pendingLeaves, pay, news, onlineOverview] = await Promise.all([
      store.list('users'),
      attendance.dayView(today),
      attendance.trend(today, 7),
      store.find('leaves', [['status', '==', 'pending']]),
      payroll.summary(month),
      announcements.list(3),
      onlineWork ? onlineWork.adminDayOverview(today) : null,
    ]);

    const employees = allUsers.filter(isTracked);
    const departments = {};
    for (const u of employees) {
      const key = u.department ?? 'Unassigned';
      departments[key] = (departments[key] ?? 0) + 1;
    }

    return {
      today,
      time: fromMinutes(minutes),
      lateCutoffPassed: minutes > toMinutes(s.workStart) + s.graceMinutes,
      working: board.working,
      holidayName: board.holidayName,
      currency: s.currency,
      counts: { employees: employees.length, ...board.counts },
      pendingApprovals: allUsers.filter((u) => u.status === 'pending' && u.emailVerified !== false).length,
      pendingLeaves: pendingLeaves.length,
      // Interns whose 6 months end within 30 days (or already ended).
      internshipsEnding: employees.filter((u) => isIntern(u) && internshipEnd(u) && internshipEnd(u) <= addDays(today, 30))
        .length,
      interns: employees.filter(isIntern).length,
      onlineWork: onlineOverview
        ? {
            counts: onlineOverview.counts,
            meetingsCount: onlineOverview.meetings.length,
          }
        : null,
      trend,
      departments: Object.entries(departments)
        .map(([name, count]) => ({ name, count }))
        .sort((a, b) => b.count - a.count),
      recentCheckIns: board.rows
        .filter((r) => r.checkIn)
        .sort((a, b) => b.checkIn.localeCompare(a.checkIn))
        .slice(0, 6),
      payroll: { month, status: pay.status, totals: pay.totals },
      announcements: news,
    };
  }

  async function employee(user) {
    const s = await settings.get();
    const { date: today } = zonedNow(s.timezone, clock());
    const [todayDay, month, balance, slips, news, onlineToday] = await Promise.all([
      attendance.todayFor(user),
      attendance.monthView(user.id, today.slice(0, 7)),
      leave.balance(user.id, Number(today.slice(0, 4))),
      payroll.mine(user.id),
      announcements.list(3),
      onlineWork ? onlineWork.employeeToday(user, today) : null,
    ]);
    return {
      today: todayDay,
      month: { month: month.month, summary: month.summary },
      leaveBalance: balance,
      latestPayslip: slips[0] ?? null,
      announcements: news,
      currency: s.currency,
      onlineWork: onlineToday,
    };
  }

  return { admin, employee };
}
