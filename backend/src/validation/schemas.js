import { parsePhoneNumberFromString } from 'libphonenumber-js/max';
import { z } from 'zod';

import { isValidDate, MONTH_RE, TIME_RE } from '../utils/dates.js';
import { LEAVE_TYPES } from '../services/leave.service.js';

/** Keep in sync with RegisterScreen.departments / Departments.all in the Flutter app. */
export const DEPARTMENTS = [
  'Software Engineering',
  'Mobile App Development',
  'Quality Assurance',
  'DevOps & Cloud',
  'UI/UX Design',
  'Data & AI',
  'Project Management',
  'Business Analysis',
  'IT Support',
  'Human Resources',
  'Finance & Admin',
  'Sales & Marketing',
  'Other',
];

// ---- primitives -------------------------------------------------------------
const email = z
  .string({ error: 'Email is required.' })
  .trim()
  .toLowerCase()
  .max(254, 'Email is too long.')
  .pipe(z.email({ error: 'Enter a valid email address.' }));

const newPassword = z
  .string({ error: 'Password is required.' })
  .min(8, 'Password must be at least 8 characters.')
  .max(128, 'Password is too long.')
  .regex(/[A-Za-z]/, 'Password must include at least one letter.')
  .regex(/\d/, 'Password must include at least one number.');

const fullName = z
  .string({ error: 'Full name is required.' })
  .trim()
  .min(2, 'Name is too short.')
  .max(80, 'Name is too long.');

/**
 * Real phone-number validation (libphonenumber). Local Sri Lankan numbers like
 * 077 123 4567 are accepted; everything is stored in international format
 * (+94771234567).
 */
function phoneSchema({ mobileOnly }) {
  return z
    .string({ error: 'Mobile number is required.' })
    .trim()
    .min(1, 'Mobile number is required.')
    .transform((value, ctx) => {
      const parsed = parsePhoneNumberFromString(value, 'LK');
      const type = parsed?.getType();
      const ok = parsed?.isValid() && (!mobileOnly || type === 'MOBILE' || type === 'FIXED_LINE_OR_MOBILE');
      if (!ok) {
        ctx.addIssue({
          code: 'custom',
          message: mobileOnly
            ? 'Enter a valid mobile number, e.g. 077 123 4567 or +94 77 123 4567.'
            : 'Enter a valid phone number, e.g. +94 77 123 4567.',
        });
        return z.NEVER;
      }
      return parsed.number;
    });
}

const phone = phoneSchema({ mobileOnly: false });
const mobile = phoneSchema({ mobileOnly: true });
const code = z.string().trim().regex(/^\d{6}$/, 'Enter the 6-digit code from the email.');

const department = z.enum(DEPARTMENTS, { error: 'Select a valid department.' });
const designation = z.string().trim().min(2, 'Designation is too short.').max(80, 'Designation is too long.');
export const date = z.string().refine(isValidDate, 'Use a valid date (YYYY-MM-DD).');
export const month = z.string().regex(MONTH_RE, 'Use a valid month (YYYY-MM).');
const time = z.string().regex(TIME_RE, 'Use a valid time (HH:mm).');
const money = z.number({ error: 'Enter an amount.' }).min(0, 'Amount cannot be negative.').max(100_000_000);

// ---- auth & profile -----------------------------------------------------------
export const registerSchema = z.object({
  fullName,
  email,
  password: newPassword,
  phone: mobile,
  department,
  // Admin sign-up needs the company's secret admin code.
  role: z.enum(['employee', 'admin']).default('employee'),
  adminCode: z.string().trim().max(100).optional(),
  employmentType: z.enum(['permanent', 'intern']).default('permanent'),
  // The day they really joined i4Matrix (may be before the app existed).
  joinDate: date.optional(),
});

export const joinDateSchema = z.object({ joinDate: date });

export const deviceSchema = z.object({
  token: z.string().trim().min(10).max(4096),
  platform: z.enum(['android', 'ios', 'web']).default('android'),
});

export const avatarSchema = z.object({ image: z.string().min(100).max(600_000) });

export const chatMessageSchema = z.object({ text: z.string().trim().min(1, 'Type a message.').max(2000) });

export const fullMoonsSchema = z.object({ year: z.number().int().min(2020).max(2100) });

export const notificationReadSchema = z.object({ id: z.string().trim().min(1).max(100).optional() });

export const letterRequestSchema = z.object({
  type: z.enum(['appointment', 'service']),
  purpose: z.string().trim().min(2, 'Tell us what the letter is for.').max(120),
  addressedTo: z.string().trim().max(120).optional().default(''),
  nic: z.string().trim().max(20).optional().default(''),
  address: z.string().trim().max(200).optional().default(''),
});

export const emailOnlySchema = z.object({ email });

export const verifyEmailSchema = z.object({ email, code });

export const resetPasswordWithCodeSchema = z.object({ email, code, newPassword });

export const loginSchema = z.object({
  email,
  password: z.string({ error: 'Password is required.' }).min(1, 'Password is required.').max(128),
});

export const changePasswordSchema = z.object({
  currentPassword: z.string().min(1, 'Enter your current password.').max(128),
  newPassword,
});

export const profileSchema = z.object({
  fullName: fullName.optional(),
  phone: phone.nullable().optional(),
});

// ---- employees (admin) -------------------------------------------------------
const employeeFields = {
  fullName,
  phone: phone.nullable().optional(),
  department,
  designation: designation.nullable().optional(),
  role: z.enum(['employee', 'admin']),
  employmentType: z.enum(['permanent', 'intern']).default('permanent'),
  joinDate: date,
  basicSalary: money,
  allowance: money,
};

export const employeeCreateSchema = z.object({ ...employeeFields, email, password: newPassword });

export const employeeUpdateSchema = z
  .object({ ...employeeFields, status: z.enum(['active', 'inactive']) })
  .partial()
  .refine((o) => Object.keys(o).length > 0, 'Nothing to update.');

export const resetPasswordSchema = z.object({ password: newPassword });

// ---- attendance, leave, payroll ------------------------------------------------
export const attendanceSetSchema = z.object({
  checkIn: time.nullable(),
  checkOut: time.nullable().optional(),
  note: z.string().trim().max(200).nullable().optional(),
});

export const leaveApplySchema = z.object({
  type: z.enum(LEAVE_TYPES, { error: 'Choose a leave type.' }),
  startDate: date,
  endDate: date,
  reason: z.string().trim().min(3, 'Please give a short reason.').max(500, 'Reason is too long.'),
});

export const leaveReviewSchema = z.object({
  note: z.string().trim().max(300).nullable().optional(),
});

export const payrollAdjustSchema = z.object({
  bonus: money,
  otherDeduction: money,
  note: z.string().trim().max(200).nullable().optional(),
});

// ---- company ------------------------------------------------------------------------
export const holidaySchema = z.object({
  date,
  name: z.string().trim().min(2, 'Name is too short.').max(80, 'Name is too long.'),
});

export const announcementSchema = z.object({
  title: z.string().trim().min(3, 'Title is too short.').max(120, 'Title is too long.'),
  body: z.string().trim().min(1, 'Write a message.').max(2000, 'Message is too long.'),
});

const rate = z.number().min(0).max(100);

export const settingsSchema = z
  .object({
    companyName: z.string().trim().min(2).max(80),
    companyAddress: z.string().trim().max(200),
    companyPhone: z.string().trim().max(40),
    companyEmail: z.union([z.literal(''), z.string().trim().email().max(120)]),
    companyWebsite: z.string().trim().max(120),
    signatoryName: z.string().trim().max(80),
    signatoryTitle: z.string().trim().max(80),
    trackingStartDate: date.nullable(),
    currency: z.string().trim().min(1).max(8),
    workStart: time,
    workEnd: time,
    graceMinutes: z.number().int().min(0).max(240),
    workingDays: z.array(z.number().int().min(0).max(6)).min(1).max(7),
    standardHours: z.number().min(1).max(24),
    overtimeMultiplier: z.number().min(1).max(5),
    epfEmployeeRate: rate,
    epfEmployerRate: rate,
    etfRate: rate,
    taxEnabled: z.boolean(),
    taxFreeMonthly: money,
    taxBrackets: z
      .array(z.object({ width: money.nullable(), rate }))
      .min(1)
      .max(12),
    leaveEntitlements: z.object({
      annual: z.number().int().min(0).max(60),
      casual: z.number().int().min(0).max(60),
      sick: z.number().int().min(0).max(60),
    }),
  })
  .partial()
  .refine((s) => !s.workStart || !s.workEnd || s.workStart < s.workEnd, {
    message: 'Work start must be before work end.',
    path: ['workEnd'],
  });

// ---- Online Work & Google Meet Verification ----------------------------------
export const meetingSchema = z.object({
  title: z.string().trim().min(2, 'Title is too short.').max(120),
  meetUrl: z.string().trim().url('Enter a valid Google Meet URL, e.g. https://meet.google.com/xyz-abcd-efg'),
  scheduledTime: time,
  description: z.string().trim().max(500).optional(),
  isActive: z.boolean().optional(),
});

export const meetingAttendanceSubmitSchema = z.object({
  meetingId: z.string().optional(),
  meetingTitle: z.string().trim().max(120).optional(),
  date,
  joinTime: time,
  screenshot: z.string().min(10, 'Please attach a screenshot proof of the Google Meet.'),
  notes: z.string().trim().max(1000).optional(),
});

export const meetingAttendanceVerifySchema = z.object({
  status: z.enum(['verified', 'rejected']),
  adminFeedback: z.string().trim().max(500).optional(),
});

export const meetingAbsenceSubmitSchema = z.object({
  meetingId: z.string().optional(),
  meetingTitle: z.string().trim().max(120).optional(),
  date,
  reasonCategory: z.enum(['internet_outage', 'power_failure', 'illness', 'client_emergency', 'other'], {
    error: 'Select a valid reason for absence.',
  }),
  reasonDetail: z.string().trim().min(5, 'Explain why you are unable to attend.').max(1000),
  proofAttachment: z.string().optional(),
});

export const meetingAbsenceReviewSchema = z.object({
  status: z.enum(['excused', 'unexcused']),
  adminNote: z.string().trim().max(500).optional(),
});

export const dailyWorkLogSubmitSchema = z.object({
  date,
  tasks: z
    .array(
      z.object({
        id: z.string().optional(),
        title: z.string().trim().min(2, 'Task title is too short.').max(150),
        status: z.enum(['completed', 'in_progress', 'blocked']),
        hoursSpent: z.number().min(0).max(24).optional(),
        deliverable: z.string().trim().max(300).optional(),
      }),
    )
    .min(1, 'Add at least one task you worked on.'),
  summary: z.string().trim().min(10, 'Provide a summary of what was accomplished today.').max(5000),
  deliverablesUrl: z.string().trim().max(1000).optional(),
  screenshots: z.array(z.string()).max(10).optional(),
  blockers: z.string().trim().max(1000).optional(),
  hoursWorked: z.number().min(0.5, 'Minimum hours worked is 0.5.').max(24, 'Maximum hours worked is 24.'),
});

export const dailyWorkLogVerifySchema = z.object({
  status: z.enum(['verified', 'needs_revision']),
  adminFeedback: z.string().trim().max(1000).optional(),
});
