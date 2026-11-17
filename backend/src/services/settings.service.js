import { zonedNow } from '../utils/dates.js';

/**
 * Company-wide settings, stored as a single document: settings/company.
 * Defaults follow Sri Lankan practice (LKR, EPF/ETF, APIT bands) and can all be
 * changed by an admin. Statutory rates should be confirmed with an accountant.
 */
export const DEFAULT_SETTINGS = Object.freeze({
  companyName: 'i4Matrix',
  // Letterhead for appointment and service letters (blank lines are left out).
  companyAddress: '',
  companyPhone: '',
  companyEmail: '',
  companyWebsite: '',
  signatoryName: '',
  signatoryTitle: 'Human Resources Manager',
  // First day attendance is tracked in the app. Earlier working days are
  // "before the app": paid normally, never counted as absent.
  trackingStartDate: null,
  timezone: 'Asia/Colombo',
  currency: 'LKR',
  workStart: '09:00',
  workEnd: '17:00',
  // Company rule: anyone checking in after workStart (9:00 AM) is late.
  graceMinutes: 0,
  workingDays: [1, 2, 3, 4, 5], // 0 = Sunday … 6 = Saturday
  standardHours: 8,
  overtimeMultiplier: 1.5,
  epfEmployeeRate: 8,
  epfEmployerRate: 12,
  etfRate: 3,
  taxEnabled: true,
  taxFreeMonthly: 150000,
  // Monthly APIT bands applied above the tax-free amount; the last band has no upper width.
  taxBrackets: [
    { width: 83333.33, rate: 6 },
    { width: 41666.67, rate: 18 },
    { width: 41666.67, rate: 24 },
    { width: 41666.67, rate: 30 },
    { width: null, rate: 36 },
  ],
  leaveEntitlements: { annual: 14, casual: 7, sick: 7 },
});

function merge(doc) {
  const { id: _id, ...saved } = doc ?? {};
  return {
    ...DEFAULT_SETTINGS,
    ...saved,
    leaveEntitlements: { ...DEFAULT_SETTINGS.leaveEntitlements, ...(saved.leaveEntitlements ?? {}) },
  };
}

export function createSettingsService({ store, hub, clock }) {
  let cache = null;

  async function get() {
    cache ??= merge(await store.get('settings', 'company'));
    return cache;
  }

  async function update(patch) {
    const next = merge({ ...(await get()), ...patch, updatedAt: clock().toISOString() });
    await store.set('settings', 'company', next);
    cache = next;
    hub.publish('settings', { audience: 'all' });
    return next;
  }

  /** Today's date (YYYY-MM-DD) in the company time zone. */
  async function today() {
    return zonedNow((await get()).timezone, clock()).date;
  }

  return { get, update, today };
}
