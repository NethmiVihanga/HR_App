import { Router } from 'express';

import { requireAuth } from '../middleware/auth.js';
import { validateBody, validValue } from '../middleware/validate.js';
import { toPublicUser } from '../services/users.service.js';
import {
  changePasswordSchema,
  avatarSchema,
  dailyWorkLogSubmitSchema,
  deviceSchema,
  date as dateSchema,
  joinDateSchema,
  leaveApplySchema,
  letterRequestSchema,
  meetingAbsenceSubmitSchema,
  meetingAttendanceSubmitSchema,
  notificationReadSchema,
  month as monthSchema,
  profileSchema,
} from '../validation/schemas.js';

/** Employee self-service: /api/me/* — always scoped to the signed-in user. */
export function meRoutes(services) {
  const { auth, users, attendance, leave, payroll, dashboard, settings, onlineWork, letters, notifications, avatars } =
    services;
  const router = Router();
  router.use(requireAuth(auth));

  const thisMonth = async () => (await settings.today()).slice(0, 7);

  router.get('/dashboard', async (req, res) => {
    res.json(await dashboard.employee(req.user));
  });

  router.patch('/profile', validateBody(profileSchema), async (req, res) => {
    res.json({ user: await users.updateProfile(req.user, req.body) });
  });

  router.post('/change-password', validateBody(changePasswordSchema), async (req, res) => {
    // Other devices are signed out; this one continues with a fresh token.
    const token = await auth.changePassword(req.user, req.body.currentPassword, req.body.newPassword);
    res.json({ ok: true, token });
  });

  // Attendance
  router.post('/attendance/check-in', async (req, res) => {
    res.json({ today: await attendance.checkIn(req.user) });
  });

  router.post('/attendance/check-out', async (req, res) => {
    res.json({ today: await attendance.checkOut(req.user) });
  });

  router.get('/attendance', async (req, res) => {
    const month = req.query.month ? validValue(monthSchema, req.query.month) : await thisMonth();
    res.json(await attendance.monthView(req.user.id, month));
  });

  // Leave
  router.get('/leaves', async (req, res) => {
    const [leaves, balance] = await Promise.all([leave.forUser(req.user.id), leave.balance(req.user.id)]);
    res.json({ leaves, balance });
  });

  router.post('/leaves', validateBody(leaveApplySchema), async (req, res) => {
    res.status(201).json({ leave: await leave.apply(req.user, req.body) });
  });

  router.post('/leaves/:id/cancel', async (req, res) => {
    await leave.cancel(req.user, req.params.id);
    res.json({ ok: true });
  });

  // Payslips (published only)
  router.get('/payslips', async (req, res) => {
    res.json({ payslips: await payroll.mine(req.user.id) });
  });

  router.get('/payslips/:month', async (req, res) => {
    res.json({ payslip: await payroll.mineOne(req.user.id, validValue(monthSchema, req.params.month)) });
  });

  // ---- Online Work & Google Meet Verification -------------------------------
  router.get('/online-work/today', async (req, res) => {
    const targetDate = req.query.date ? validValue(dateSchema, req.query.date) : null;
    res.json(await onlineWork.employeeToday(req.user, targetDate));
  });

  router.post('/online-work/meeting-attendance', validateBody(meetingAttendanceSubmitSchema), async (req, res) => {
    res.status(201).json({ attendance: await onlineWork.submitAttendance(req.user, req.body) });
  });

  router.post('/online-work/meeting-absence', validateBody(meetingAbsenceSubmitSchema), async (req, res) => {
    res.status(201).json({ absence: await onlineWork.submitAbsence(req.user, req.body) });
  });

  router.get('/online-work/work-logs', async (req, res) => {
    const month = req.query.month ? validValue(monthSchema, req.query.month) : null;
    res.json({ workLogs: await onlineWork.listWorkLogsForUser(req.user.id, { month }) });
  });

  router.get('/online-work/work-log/:date', async (req, res) => {
    const d = validValue(dateSchema, req.params.date);
    res.json({ workLog: await onlineWork.getWorkLog(req.user.id, d) });
  });

  router.post('/online-work/work-log', validateBody(dailyWorkLogSubmitSchema), async (req, res) => {
    res.status(201).json({ workLog: await onlineWork.submitWorkLog(req.user, req.body) });
  });

  // ---- join date (asked once of employees who signed up before it was asked)
  router.post('/join-date', validateBody(joinDateSchema), async (req, res) => {
    res.json({ user: await auth.confirmJoinDate(req.user.id, req.body.joinDate) });
  });

  // ---- profile photo ------------------------------------------------------------
  router.put('/avatar', validateBody(avatarSchema), async (req, res) => {
    await avatars.set(req.user.id, req.body.image);
    res.json({ user: toPublicUser(await users.mustGet(req.user.id)) });
  });

  router.delete('/avatar', async (req, res) => {
    await avatars.remove(req.user.id);
    res.json({ user: toPublicUser(await users.mustGet(req.user.id)) });
  });

  // ---- notifications ----------------------------------------------------------
  router.get('/notifications', async (req, res) => {
    res.json(await notifications.list(req.user.id));
  });

  /** Mark one notification read, or all of them when no id is given. */
  router.post('/notifications/read', validateBody(notificationReadSchema), async (req, res) => {
    res.json(await notifications.markRead(req.user.id, req.body.id));
  });

  /** The phone's push token, so notifications reach it when the app is closed. */
  router.post('/devices', validateBody(deviceSchema), async (req, res) => {
    await notifications.registerDevice(req.user.id, req.body.token, req.body.platform);
    res.json({ ok: true });
  });

  router.post('/devices/remove', validateBody(deviceSchema), async (req, res) => {
    await notifications.removeDevice(req.body.token);
    res.json({ ok: true });
  });

  // ---- letters (appointment / service) --------------------------------------
  router.get('/letters', async (req, res) => {
    res.json({ letters: await letters.mine(req.user.id) });
  });

  router.post('/letters', validateBody(letterRequestSchema), async (req, res) => {
    res.status(201).json({ letter: await letters.request(req.user, req.body) });
  });

  return router;
}
