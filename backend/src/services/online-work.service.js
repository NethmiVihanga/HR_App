import { AppError } from '../utils/app-error.js';
import { zonedNow } from '../utils/dates.js';
import { isTracked, toDirectoryEntry } from './users.service.js';

export function createOnlineWorkService({ store, hub, settings, users, attendance, clock = () => new Date() }) {
  const todayDate = async () => {
    const s = await settings.get();
    return zonedNow(s.timezone, clock()).date;
  };

  // ---- Google Meetings Management -------------------------------------------
  async function listMeetings() {
    const meetings = await store.list('meetings');
    if (meetings.length === 0) {
      // Return a standard default Google Meet session if none configured yet
      return [
        {
          id: 'daily-standup-default',
          title: 'Daily Team Sync & Standup',
          meetUrl: 'https://meet.google.com/xyz-i4matrix-meet',
          scheduledTime: '09:30',
          description: 'Daily remote sync. Join with camera on and submit attendance verification.',
          isActive: true,
          isDefault: true,
        },
      ];
    }
    return meetings.sort((a, b) => (a.scheduledTime || '').localeCompare(b.scheduledTime || ''));
  }

  async function saveMeeting(data) {
    const id = data.id || store.newId('meetings');
    const meeting = {
      ...data,
      id,
      isActive: data.isActive ?? true,
      updatedAt: clock().toISOString(),
      createdAt: data.createdAt || clock().toISOString(),
    };
    await store.set('meetings', id, meeting);
    hub.publish('meeting_schedule', { audience: 'all' });
    return meeting;
  }

  async function deleteMeeting(id) {
    await store.delete('meetings', id);
    hub.publish('meeting_schedule', { audience: 'all' });
  }

  // ---- Meeting Attendance Verification --------------------------------------
  async function submitAttendance(user, data) {
    const date = data.date;
    const id = `${user.id}_${date}`;
    const now = clock().toISOString();

    const record = {
      id,
      userId: user.id,
      userName: user.fullName,
      userEmail: user.email,
      department: user.department ?? 'General',
      meetingId: data.meetingId || 'daily-standup-default',
      meetingTitle: data.meetingTitle || 'Daily Team Sync & Standup',
      date,
      joinTime: data.joinTime,
      screenshot: data.screenshot,
      notes: data.notes || '',
      status: 'pending', // 'pending' | 'verified' | 'rejected'
      adminFeedback: null,
      verifiedBy: null,
      verifiedAt: null,
      createdAt: now,
      updatedAt: now,
    };

    await store.set('meeting_attendances', id, record);

    // Also trigger check-in on the main attendance tracker if the employee has not checked in today
    try {
      const today = await todayDate();
      if (date === today) {
        const currentAtt = await attendance.todayFor(user);
        if (!currentAtt.checkIn) {
          await attendance.checkIn(user);
        }
      }
    } catch {
      // Ignore if already checked in or outside allowed time
    }

    hub.publish('meeting_attendance', { userId: user.id, audience: 'default' });
    return record;
  }

  async function getAttendance(userId, date) {
    const id = `${userId}_${date}`;
    return await store.get('meeting_attendances', id);
  }

  async function listAttendances({ date, status }) {
    let list = await store.list('meeting_attendances');
    if (date) list = list.filter((r) => r.date === date);
    if (status) list = list.filter((r) => r.status === status);
    return list.sort((a, b) => (b.createdAt || '').localeCompare(a.createdAt || ''));
  }

  async function verifyAttendance(adminUser, id, { status, adminFeedback }) {
    const existing = await store.get('meeting_attendances', id);
    if (!existing) throw new AppError('Meeting attendance record not found.', 404);

    const patch = {
      status, // 'verified' | 'rejected'
      adminFeedback: adminFeedback || null,
      verifiedBy: adminUser.fullName,
      verifiedById: adminUser.id,
      verifiedAt: clock().toISOString(),
      updatedAt: clock().toISOString(),
    };

    await store.update('meeting_attendances', id, patch);
    const updated = { ...existing, ...patch };

    hub.publish('meeting_attendance', { userId: existing.userId, audience: 'default' });
    return updated;
  }

  // ---- Meeting Absence Notice (Inability to attend) --------------------------
  async function submitAbsence(user, data) {
    const date = data.date;
    const id = `${user.id}_${date}`;
    const now = clock().toISOString();

    const record = {
      id,
      userId: user.id,
      userName: user.fullName,
      userEmail: user.email,
      department: user.department ?? 'General',
      meetingId: data.meetingId || 'daily-standup-default',
      meetingTitle: data.meetingTitle || 'Daily Team Sync & Standup',
      date,
      reasonCategory: data.reasonCategory,
      reasonDetail: data.reasonDetail,
      proofAttachment: data.proofAttachment || null,
      status: 'reported', // 'reported' | 'excused' | 'unexcused'
      adminNote: null,
      reviewedBy: null,
      reviewedAt: null,
      createdAt: now,
      updatedAt: now,
    };

    await store.set('meeting_absences', id, record);

    hub.publish('meeting_absence', { userId: user.id, audience: 'default' });
    return record;
  }

  async function getAbsence(userId, date) {
    const id = `${userId}_${date}`;
    return await store.get('meeting_absences', id);
  }

  async function listAbsences({ date, status }) {
    let list = await store.list('meeting_absences');
    if (date) list = list.filter((r) => r.date === date);
    if (status) list = list.filter((r) => r.status === status);
    return list.sort((a, b) => (b.createdAt || '').localeCompare(a.createdAt || ''));
  }

  async function reviewAbsence(adminUser, id, { status, adminNote }) {
    const existing = await store.get('meeting_absences', id);
    if (!existing) throw new AppError('Absence notice record not found.', 404);

    const patch = {
      status, // 'excused' | 'unexcused'
      adminNote: adminNote || null,
      reviewedBy: adminUser.fullName,
      reviewedById: adminUser.id,
      reviewedAt: clock().toISOString(),
      updatedAt: clock().toISOString(),
    };

    await store.update('meeting_absences', id, patch);
    const updated = { ...existing, ...patch };

    hub.publish('meeting_absence', { userId: existing.userId, audience: 'default' });
    return updated;
  }

  // ---- Daily Work Logs (Assigned Work & Deliverables) -----------------------
  async function submitWorkLog(user, data) {
    const date = data.date;
    const id = `${user.id}_${date}`;
    const now = clock().toISOString();

    const tasks = (data.tasks || []).map((t, index) => ({
      id: t.id || `task_${index + 1}`,
      title: t.title,
      status: t.status || 'completed', // 'completed' | 'in_progress' | 'blocked'
      hoursSpent: t.hoursSpent ?? null,
      deliverable: t.deliverable || null,
    }));

    const existing = await store.get('daily_work_logs', id);

    const record = {
      id,
      userId: user.id,
      userName: user.fullName,
      userEmail: user.email,
      department: user.department ?? 'General',
      date,
      tasks,
      summary: data.summary,
      deliverablesUrl: data.deliverablesUrl || null,
      screenshots: data.screenshots || [],
      blockers: data.blockers || null,
      hoursWorked: data.hoursWorked,
      status: 'submitted', // 'submitted' | 'verified' | 'needs_revision'
      adminFeedback: null,
      verifiedBy: null,
      verifiedAt: null,
      createdAt: existing?.createdAt || now,
      updatedAt: now,
    };

    await store.set('daily_work_logs', id, record);

    hub.publish('work_log', { userId: user.id, audience: 'default' });
    return record;
  }

  async function getWorkLog(userId, date) {
    const id = `${userId}_${date}`;
    return await store.get('daily_work_logs', id);
  }

  async function listWorkLogsForUser(userId, { month }) {
    let list = await store.list('daily_work_logs');
    list = list.filter((l) => l.userId === userId);
    if (month) list = list.filter((l) => l.date.startsWith(month));
    return list.sort((a, b) => b.date.localeCompare(a.date));
  }

  async function listWorkLogs({ date, status, userId }) {
    let list = await store.list('daily_work_logs');
    if (date) list = list.filter((r) => r.date === date);
    if (userId) list = list.filter((r) => r.userId === userId);
    if (status) list = list.filter((r) => r.status === status);
    return list.sort((a, b) => (b.createdAt || '').localeCompare(a.createdAt || ''));
  }

  async function verifyWorkLog(adminUser, id, { status, adminFeedback }) {
    const existing = await store.get('daily_work_logs', id);
    if (!existing) throw new AppError('Daily work log not found.', 404);

    const patch = {
      status, // 'verified' | 'needs_revision'
      adminFeedback: adminFeedback || null,
      verifiedBy: adminUser.fullName,
      verifiedById: adminUser.id,
      verifiedAt: clock().toISOString(),
      updatedAt: clock().toISOString(),
    };

    await store.update('daily_work_logs', id, patch);
    const updated = { ...existing, ...patch };

    hub.publish('work_log', { userId: existing.userId, audience: 'default' });
    return updated;
  }

  // ---- Combined Views -------------------------------------------------------
  async function employeeToday(user, targetDate) {
    const date = targetDate || (await todayDate());
    const [meetings, attendanceRec, absenceRec, workLog] = await Promise.all([
      listMeetings(),
      getAttendance(user.id, date),
      getAbsence(user.id, date),
      getWorkLog(user.id, date),
    ]);

    return {
      date,
      meetings,
      meetingAttendance: attendanceRec,
      meetingAbsence: absenceRec,
      dailyWorkLog: workLog,
    };
  }

  async function adminDayOverview(targetDate) {
    const date = targetDate || (await todayDate());
    const [allUsers, meetings, attendances, absences, workLogs] = await Promise.all([
      store.list('users'),
      listMeetings(),
      listAttendances({ date }),
      listAbsences({ date }),
      listWorkLogs({ date }),
    ]);

    const employees = allUsers.filter(isTracked).map(toDirectoryEntry);
    const attMap = new Map(attendances.map((a) => [a.userId, a]));
    const absMap = new Map(absences.map((a) => [a.userId, a]));
    const workMap = new Map(workLogs.map((w) => [w.userId, w]));

    const rows = employees.map((emp) => {
      const att = attMap.get(emp.id) || null;
      const abs = absMap.get(emp.id) || null;
      const work = workMap.get(emp.id) || null;

      let meetingStatus = 'not_attended';
      if (att) meetingStatus = att.status; // 'pending' | 'verified' | 'rejected'
      else if (abs) meetingStatus = abs.status === 'excused' ? 'excused' : 'absence_reported';

      return {
        user: emp,
        meetingAttendance: att,
        meetingAbsence: abs,
        dailyWorkLog: work,
        meetingStatus,
        workStatus: work ? work.status : 'not_submitted',
      };
    });

    const counts = {
      totalEmployees: employees.length,
      meetingVerified: attendances.filter((a) => a.status === 'verified').length,
      meetingPending: attendances.filter((a) => a.status === 'pending').length,
      meetingRejected: attendances.filter((a) => a.status === 'rejected').length,
      meetingAbsences: absences.length,
      meetingAbsencesExcused: absences.filter((a) => a.status === 'excused').length,
      workLogsVerified: workLogs.filter((w) => w.status === 'verified').length,
      workLogsPending: workLogs.filter((w) => w.status === 'submitted').length,
      workLogsNeedsRevision: workLogs.filter((w) => w.status === 'needs_revision').length,
      workLogsTotal: workLogs.length,
    };

    return {
      date,
      meetings,
      counts,
      rows,
      attendances,
      absences,
      workLogs,
    };
  }

  return {
    listMeetings,
    saveMeeting,
    deleteMeeting,
    submitAttendance,
    getAttendance,
    listAttendances,
    verifyAttendance,
    submitAbsence,
    getAbsence,
    listAbsences,
    reviewAbsence,
    submitWorkLog,
    getWorkLog,
    listWorkLogsForUser,
    listWorkLogs,
    verifyWorkLog,
    employeeToday,
    adminDayOverview,
  };
}
