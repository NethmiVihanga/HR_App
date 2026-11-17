import { Router } from 'express';

import { requireAuth, requireRole } from '../middleware/auth.js';
import { validateBody, validValue } from '../middleware/validate.js';
import { toPublicUser } from '../services/users.service.js';
import { eachDay, monthRange } from '../utils/dates.js';
import { fullMoonDates } from '../utils/moon.js';
import {
  announcementSchema,
  fullMoonsSchema,
  attendanceSetSchema,
  dailyWorkLogVerifySchema,
  date as dateSchema,
  employeeCreateSchema,
  employeeUpdateSchema,
  holidaySchema,
  leaveReviewSchema,
  meetingAbsenceReviewSchema,
  meetingAttendanceVerifySchema,
  meetingSchema,
  month as monthSchema,
  payrollAdjustSchema,
  resetPasswordSchema,
  settingsSchema,
} from '../validation/schemas.js';

/** Admin console: /api/admin/* */
export function adminRoutes(services) {
  const {
    auth,
    users,
    attendance,
    leave,
    payroll,
    dashboard,
    settings,
    holidays,
    announcements,
    onlineWork,
    letters,
  } = services;
  const router = Router();
  router.use(requireAuth(auth), requireRole('admin'));

  const today = () => settings.today();

  router.get('/dashboard', async (_req, res) => {
    res.json(await dashboard.admin());
  });

  // ---- Employees ---------------------------------------------------------------
  router.get('/employees', async (req, res) => {
    const { status, q } = req.query;
    res.json({ employees: await users.list({ status, q }) });
  });

  router.post('/employees', validateBody(employeeCreateSchema), async (req, res) => {
    await services.checkEmailDomain(req.body.email);
    const user = await users.createByAdmin(req.body);
    res.status(201).json({ employee: toPublicUser(user) });
  });

  router.get('/employees/:id', async (req, res) => {
    res.json({ employee: toPublicUser(await users.mustGet(req.params.id)) });
  });

  router.patch('/employees/:id', validateBody(employeeUpdateSchema), async (req, res) => {
    res.json({ employee: await users.update(req.user, req.params.id, req.body) });
  });

  router.post('/employees/:id/reset-password', validateBody(resetPasswordSchema), async (req, res) => {
    await users.setPassword(req.params.id, req.body.password);
    res.json({ ok: true });
  });

  router.get('/employees/:id/attendance', async (req, res) => {
    const month = req.query.month ? validValue(monthSchema, req.query.month) : (await today()).slice(0, 7);
    res.json(await attendance.monthView(req.params.id, month));
  });

  // ---- Attendance ------------------------------------------------------------------
  router.get('/attendance', async (req, res) => {
    const date = req.query.date ? validValue(dateSchema, req.query.date) : await today();
    res.json(await attendance.dayView(date));
  });

  /** Day-by-day counts for a month (who was in / absent / on leave). */
  router.get('/attendance/month', async (req, res) => {
    const month = validValue(monthSchema, req.query.month ?? (await today()).slice(0, 7));
    const { start, end } = monthRange(month);
    const last = [end, await today()].sort()[0];
    const days = last < start ? [] : await attendance.trend(last, eachDay(start, last).length);
    res.json({ month, days });
  });

  router.put('/attendance/:userId/:date', validateBody(attendanceSetSchema), async (req, res) => {
    const date = validValue(dateSchema, req.params.date);
    res.json({ day: await attendance.adminSet(req.params.userId, date, req.body) });
  });

  // ---- Leave -------------------------------------------------------------------------
  router.get('/leaves', async (req, res) => {
    res.json({ leaves: await leave.adminList(req.query.status) });
  });

  router.post('/leaves/:id/approve', validateBody(leaveReviewSchema), async (req, res) => {
    res.json({ leave: await leave.review(req.user, req.params.id, 'approved', req.body.note) });
  });

  router.post('/leaves/:id/reject', validateBody(leaveReviewSchema), async (req, res) => {
    res.json({ leave: await leave.review(req.user, req.params.id, 'rejected', req.body.note) });
  });

  // ---- Payroll ------------------------------------------------------------------------
  router.get('/payroll/:month', async (req, res) => {
    res.json(await payroll.summary(validValue(monthSchema, req.params.month)));
  });

  router.post('/payroll/:month/generate', async (req, res) => {
    res.json(await payroll.generate(req.user, validValue(monthSchema, req.params.month)));
  });

  router.patch('/payroll/:month/:userId', validateBody(payrollAdjustSchema), async (req, res) => {
    const month = validValue(monthSchema, req.params.month);
    res.json({ payslip: await payroll.adjust(month, req.params.userId, req.body) });
  });

  router.post('/payroll/:month/publish', async (req, res) => {
    res.json(await payroll.publish(validValue(monthSchema, req.params.month)));
  });

  // ---- Company ------------------------------------------------------------------------
  router.post('/holidays', validateBody(holidaySchema), async (req, res) => {
    res.status(201).json({ holiday: await holidays.add(req.body) });
  });

  /** Adds every full moon (Poya) day of a year; HR can then edit or remove them. */
  router.post('/holidays/full-moons', validateBody(fullMoonsSchema), async (req, res) => {
    const added = await holidays.addMany(
      fullMoonDates(req.body.year).map((date) => ({ date, name: 'Full Moon Poya Day' })),
    );
    res.json({ added, holidays: await holidays.list(String(req.body.year)) });
  });

  router.delete('/holidays/:date', async (req, res) => {
    await holidays.remove(validValue(dateSchema, req.params.date));
    res.json({ ok: true });
  });

  router.post('/announcements', validateBody(announcementSchema), async (req, res) => {
    res.status(201).json({ announcement: await announcements.create(req.user, req.body) });
  });

  router.delete('/announcements/:id', async (req, res) => {
    await announcements.remove(req.params.id);
    res.json({ ok: true });
  });

  router.put('/settings', validateBody(settingsSchema), async (req, res) => {
    res.json({ settings: await settings.update(req.body) });
  });

  // ---- Online Work & Google Meet Management ----------------------------------
  router.get('/online-work/overview', async (req, res) => {
    const d = req.query.date ? validValue(dateSchema, req.query.date) : await today();
    res.json(await onlineWork.adminDayOverview(d));
  });

  router.get('/online-work/meetings', async (_req, res) => {
    res.json({ meetings: await onlineWork.listMeetings() });
  });

  router.post('/online-work/meetings', validateBody(meetingSchema), async (req, res) => {
    res.status(201).json({ meeting: await onlineWork.saveMeeting(req.body) });
  });

  router.delete('/online-work/meetings/:id', async (req, res) => {
    await onlineWork.deleteMeeting(req.params.id);
    res.json({ ok: true });
  });

  router.get('/online-work/attendances', async (req, res) => {
    const d = req.query.date ? validValue(dateSchema, req.query.date) : undefined;
    res.json({ attendances: await onlineWork.listAttendances({ date: d, status: req.query.status }) });
  });

  router.post('/online-work/attendances/:id/verify', validateBody(meetingAttendanceVerifySchema), async (req, res) => {
    res.json({ attendance: await onlineWork.verifyAttendance(req.user, req.params.id, req.body) });
  });

  router.get('/online-work/absences', async (req, res) => {
    const d = req.query.date ? validValue(dateSchema, req.query.date) : undefined;
    res.json({ absences: await onlineWork.listAbsences({ date: d, status: req.query.status }) });
  });

  router.post('/online-work/absences/:id/review', validateBody(meetingAbsenceReviewSchema), async (req, res) => {
    res.json({ absence: await onlineWork.reviewAbsence(req.user, req.params.id, req.body) });
  });

  router.get('/online-work/work-logs', async (req, res) => {
    const d = req.query.date ? validValue(dateSchema, req.query.date) : undefined;
    res.json({ workLogs: await onlineWork.listWorkLogs({ date: d, status: req.query.status, userId: req.query.userId }) });
  });

  router.post('/online-work/work-logs/:id/verify', validateBody(dailyWorkLogVerifySchema), async (req, res) => {
    res.json({ workLog: await onlineWork.verifyWorkLog(req.user, req.params.id, req.body) });
  });

  // ---- letters issued to employees -------------------------------------------
  router.get('/letters', async (req, res) => {
    res.json({ letters: await letters.all() });
  });

  return router;
}
