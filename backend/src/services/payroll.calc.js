const round2 = (n) => Math.round((n + Number.EPSILON) * 100) / 100;

/** Progressive tax on the monthly amount above `taxFreeMonthly`. */
export function progressiveTax(taxable, { taxFreeMonthly, taxBrackets }) {
  let remaining = Math.max(0, taxable - taxFreeMonthly);
  let tax = 0;
  for (const { width, rate } of taxBrackets) {
    if (remaining <= 0) break;
    const portion = width == null ? remaining : Math.min(remaining, width);
    tax += (portion * rate) / 100;
    remaining -= portion;
  }
  return round2(tax);
}

/**
 * Pure payslip maths.
 *
 *   daily rate   = basic ÷ working days in the month
 *   hourly rate  = basic ÷ (working days × standard hours)
 *   no-pay       = daily rate × unpaid days (absent + unpaid leave + days before joining)
 *   overtime     = hourly rate × OT multiplier × overtime hours
 *   EPF / ETF    = % of (basic − no-pay)
 *   tax          = progressive bands on (earnings − no-pay)
 *   net pay      = earnings − deductions
 */
export function computePayslip(inputs, adjustments, rates) {
  const { basicSalary, allowance, workingDays, unpaidDays, overtimeMinutes } = inputs;
  const dailyRate = workingDays ? basicSalary / workingDays : 0;
  const hourlyRate = workingDays ? basicSalary / (workingDays * rates.standardHours) : 0;

  const noPay = round2(Math.min(basicSalary, dailyRate * unpaidDays));
  const overtime = round2((hourlyRate * rates.overtimeMultiplier * overtimeMinutes) / 60);
  const bonus = round2(adjustments.bonus ?? 0);
  const other = round2(adjustments.otherDeduction ?? 0);

  const earningsTotal = round2(basicSalary + allowance + overtime + bonus);
  const contributionBase = Math.max(0, basicSalary - noPay);
  const epfEmployee = round2((contributionBase * rates.epfEmployeeRate) / 100);
  const tax = rates.taxEnabled ? progressiveTax(earningsTotal - noPay, rates) : 0;
  const deductionsTotal = round2(noPay + epfEmployee + tax + other);

  return {
    dailyRate: round2(dailyRate),
    hourlyRate: round2(hourlyRate),
    earnings: { basic: basicSalary, allowance, overtime, bonus, total: earningsTotal },
    deductions: { noPay, epfEmployee, tax, other, total: deductionsTotal },
    employer: {
      epf: round2((contributionBase * rates.epfEmployerRate) / 100),
      etf: round2((contributionBase * rates.etfRate) / 100),
    },
    netPay: round2(earningsTotal - deductionsTotal),
  };
}

export const RATE_KEYS = [
  'standardHours',
  'overtimeMultiplier',
  'epfEmployeeRate',
  'epfEmployerRate',
  'etfRate',
  'taxEnabled',
  'taxFreeMonthly',
  'taxBrackets',
];
