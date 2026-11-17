import { AppError } from '../utils/app-error.js';
import { monthRange, zonedNow } from '../utils/dates.js';
import { computePayslip, RATE_KEYS } from './payroll.calc.js';

const round2 = (n) => Math.round((n + Number.EPSILON) * 100) / 100;
const slipId = (userId, month) => `${userId}_${month}`;
const byName = (a, b) => a.employee.fullName.localeCompare(b.employee.fullName);

/**
 * payslips/{userId}_{YYYY-MM}. Lifecycle: generate (draft) → adjust → publish.
 * Employees only ever see published payslips. Rates are snapshotted on each
 * payslip so later settings changes never alter a past payslip.
 */
export function createPayrollService({ store, settings, users, attendance, hub, clock }) {
  const now = () => clock().toISOString();

  async function currentMonth() {
    const s = await settings.get();
    return zonedNow(s.timezone, clock()).date.slice(0, 7);
  }

  const forMonth = (month) => store.find('payslips', [['month', '==', month]]);

  function totals(slips) {
    const add = (fn) => round2(slips.reduce((n, p) => n + fn(p), 0));
    return {
      count: slips.length,
      earnings: add((p) => p.earnings.total),
      deductions: add((p) => p.deductions.total),
      netPay: add((p) => p.netPay),
      employerEpf: add((p) => p.employer.epf),
      employerEtf: add((p) => p.employer.etf),
    };
  }

  async function summary(month) {
    const [slips, s] = await Promise.all([forMonth(month), settings.get()]);
    slips.sort(byName);
    const status =
      slips.length === 0 ? 'none' : slips.every((p) => p.status === 'published') ? 'published' : 'draft';
    return {
      month,
      status,
      isCurrentMonth: month === (await currentMonth()),
      currency: s.currency,
      totals: totals(slips),
      payslips: slips,
    };
  }

  async function generate(actor, month) {
    if (month > (await currentMonth())) {
      throw AppError.validation('Payroll cannot be run for a future month.');
    }
    const existing = await forMonth(month);
    if (existing.some((p) => p.status === 'published')) {
      throw AppError.conflict('Payroll for this month has already been published.', 'ALREADY_PUBLISHED');
    }

    const s = await settings.get();
    const { end } = monthRange(month);
    // Interns work unpaid, so they never get a payslip.
    const employees = (await users.activeEmployees()).filter(
      (u) => u.employmentType !== 'intern' && (!u.joinDate || u.joinDate <= end),
    );
    if (employees.length === 0) {
      throw AppError.validation('There are no paid employees to pay for this month (interns are unpaid).');
    }

    const rates = Object.fromEntries(RATE_KEYS.map((k) => [k, s[k]]));
    const previous = new Map(existing.map((p) => [p.userId, p]));
    const ops = [];
    for (const u of employees) {
      const inputs = await attendance.payrollInputs(u, month);
      const adjustments = previous.get(u.id)?.adjustments ?? { bonus: 0, otherDeduction: 0, note: null };
      ops.push({
        op: 'set',
        col: 'payslips',
        id: slipId(u.id, month),
        data: {
          userId: u.id,
          month,
          employee: {
            fullName: u.fullName,
            email: u.email,
            employeeCode: u.employeeCode,
            department: u.department ?? null,
            designation: u.designation ?? null,
          },
          status: 'draft',
          currency: s.currency,
          rates,
          inputs,
          adjustments,
          ...computePayslip(inputs, adjustments, rates),
          generatedAt: now(),
          generatedBy: actor.id,
          publishedAt: null,
        },
      });
    }
    // Drop drafts for people who are no longer active.
    for (const p of existing) {
      if (!employees.some((u) => u.id === p.userId)) ops.push({ op: 'delete', col: 'payslips', id: p.id });
    }
    await store.batch(ops);
    hub.publish('payroll', { audience: 'admins' });
    return summary(month);
  }

  async function adjust(month, userId, { bonus, otherDeduction, note }) {
    const id = slipId(userId, month);
    const slip = await store.get('payslips', id);
    if (!slip) throw AppError.notFound('Payslip not found. Generate payroll for this month first.');
    if (slip.status === 'published') {
      throw AppError.conflict('Published payslips cannot be changed.', 'ALREADY_PUBLISHED');
    }
    const adjustments = { bonus, otherDeduction, note: note ?? null };
    await store.update('payslips', id, {
      adjustments,
      ...computePayslip(slip.inputs, adjustments, slip.rates),
      updatedAt: now(),
    });
    hub.publish('payroll', { audience: 'admins' });
    return store.get('payslips', id);
  }

  async function publish(month) {
    const drafts = (await forMonth(month)).filter((p) => p.status === 'draft');
    if (drafts.length === 0) {
      throw AppError.conflict('There are no draft payslips to publish for this month.', 'NOTHING_TO_PUBLISH');
    }
    const publishedAt = now();
    await store.batch(
      drafts.map((p) => ({ op: 'update', col: 'payslips', id: p.id, data: { status: 'published', publishedAt } })),
    );
    hub.publish('payroll', { audience: 'admins' });
    for (const p of drafts) hub.publish('payslip', { userId: p.userId, audience: 'user' });
    return summary(month);
  }

  async function mine(userId) {
    return (await store.find('payslips', [['userId', '==', userId]]))
      .filter((p) => p.status === 'published')
      .sort((a, b) => b.month.localeCompare(a.month));
  }

  async function mineOne(userId, month) {
    const slip = await store.get('payslips', slipId(userId, month));
    if (!slip || slip.status !== 'published') throw AppError.notFound('Payslip not found.');
    return slip;
  }

  return { summary, generate, adjust, publish, mine, mineOne };
}
