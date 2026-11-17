import assert from 'node:assert/strict';
import { test } from 'node:test';

import { computePayslip, progressiveTax } from '../src/services/payroll.calc.js';
import { DEFAULT_SETTINGS } from '../src/services/settings.service.js';

test('progressive tax applies each band in turn above the tax-free amount', () => {
  assert.equal(progressiveTax(150000, DEFAULT_SETTINGS), 0);
  // 150,000 above the threshold: 83,333.33 @6% + 41,666.67 @18% + 25,000 @24%
  assert.equal(progressiveTax(300000, DEFAULT_SETTINGS), 18500);
});

test('payslip: no-pay, overtime, EPF/ETF and net pay', () => {
  const p = computePayslip(
    { basicSalary: 100000, allowance: 10000, workingDays: 20, unpaidDays: 5, overtimeMinutes: 85 },
    { bonus: 0, otherDeduction: 0 },
    DEFAULT_SETTINGS,
  );
  assert.equal(p.dailyRate, 5000);
  assert.equal(p.deductions.noPay, 25000);
  assert.equal(p.earnings.overtime, 1328.13); // 625/h × 1.5 × 85/60
  assert.equal(p.deductions.epfEmployee, 6000); // 8% of 75,000
  assert.equal(p.employer.epf, 9000);
  assert.equal(p.employer.etf, 2250);
  assert.equal(p.deductions.tax, 0);
  assert.equal(p.netPay, 80328.13);
});

test('payslip never deducts more no-pay than the basic salary', () => {
  const p = computePayslip(
    { basicSalary: 50000, allowance: 0, workingDays: 10, unpaidDays: 30, overtimeMinutes: 0 },
    {},
    DEFAULT_SETTINGS,
  );
  assert.equal(p.deductions.noPay, 50000);
  assert.equal(p.deductions.epfEmployee, 0);
});
