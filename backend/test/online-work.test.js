import test from 'node:test';
import assert from 'node:assert/strict';

import { MemoryStore } from '../src/db/memory-store.js';
import { nullHub } from '../src/realtime/hub.js';
import { createOnlineWorkService } from '../src/services/online-work.service.js';
import { createSettingsService } from '../src/services/settings.service.js';

test('Online Work & Google Meet verification service workflow', async (t) => {
  const store = new MemoryStore();
  const base = { store, hub: nullHub, clock: () => new Date('2026-11-16T10:00:00Z') };
  const settings = createSettingsService(base);
  const attendance = {
    todayFor: async () => ({ checkIn: null }),
    checkIn: async () => {},
  };
  const users = {};

  const online = createOnlineWorkService({
    ...base,
    settings,
    attendance,
    users,
  });

  const empUser = {
    id: 'emp_01',
    fullName: 'Kamal Perera',
    email: 'kamal@i4matrix.com',
    role: 'employee',
    department: 'Software Engineering',
  };

  const adminUser = {
    id: 'admin_01',
    fullName: 'HR Admin',
    email: 'admin@i4matrix.com',
    role: 'admin',
  };

  await t.test('list meetings returns default meeting if none configured', async () => {
    const meetings = await online.listMeetings();
    assert.equal(meetings.length, 1);
    assert.match(meetings[0].meetUrl, /meet\.google\.com/);
  });

  await t.test('admin can create and customize Google Meet session', async () => {
    const created = await online.saveMeeting({
      title: 'Morning Daily Standup',
      meetUrl: 'https://meet.google.com/abc-1234-xyz',
      scheduledTime: '09:00',
      description: 'Camera on mandatory. Attendance verified via screenshot.',
    });
    assert.equal(created.title, 'Morning Daily Standup');

    const list = await online.listMeetings();
    assert.equal(list.length, 1);
    assert.equal(list[0].scheduledTime, '09:00');
  });

  await t.test('employee can submit meeting attendance proof screenshot', async () => {
    const record = await online.submitAttendance(empUser, {
      date: '2026-11-16',
      joinTime: '09:02',
      screenshot: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      notes: 'Discussed sprint backlog and UI components.',
    });
    assert.equal(record.status, 'pending');
    assert.equal(record.userName, 'Kamal Perera');
    assert.equal(record.joinTime, '09:02');

    const overview = await online.adminDayOverview('2026-11-16');
    assert.equal(overview.counts.meetingPending, 1);
  });

  await t.test('admin can verify employee meeting attendance', async () => {
    const attendances = await online.listAttendances({ date: '2026-11-16' });
    assert.equal(attendances.length, 1);

    const verified = await online.verifyAttendance(adminUser, attendances[0].id, {
      status: 'verified',
      adminFeedback: 'Attendance confirmed on Google Meet. Good job!',
    });
    assert.equal(verified.status, 'verified');
    assert.equal(verified.verifiedBy, 'HR Admin');

    const overview = await online.adminDayOverview('2026-11-16');
    assert.equal(overview.counts.meetingVerified, 1);
    assert.equal(overview.counts.meetingPending, 0);
  });

  await t.test('employee can inform if unable to attend meeting (absence notice)', async () => {
    const absence = await online.submitAbsence(empUser, {
      date: '2026-11-17',
      reasonCategory: 'internet_outage',
      reasonDetail: 'Fiber internet line severed in the neighborhood, estimated 3 hours to restore.',
    });
    assert.equal(absence.status, 'reported');
    assert.equal(absence.reasonCategory, 'internet_outage');

    const reviewed = await online.reviewAbsence(adminUser, absence.id, {
      status: 'excused',
      adminNote: 'Understood. Please review meeting recording when connection is back.',
    });
    assert.equal(reviewed.status, 'excused');
    assert.equal(reviewed.reviewedBy, 'HR Admin');
  });

  await t.test('employee can submit daily work log with assigned tasks and proof', async () => {
    const log = await online.submitWorkLog(empUser, {
      date: '2026-11-16',
      tasks: [
        { title: 'Implement Auth Service APIs', status: 'completed', hoursSpent: 4 },
        { title: 'Flutter Attendance Dashboard', status: 'in_progress', hoursSpent: 3.5 },
      ],
      summary: 'Completed JWT authentication and started work on the real-time attendance screen.',
      deliverablesUrl: 'https://github.com/company/repo/pull/42',
      screenshots: ['data:image/png;base64,mockdata'],
      hoursWorked: 7.5,
    });
    assert.equal(log.status, 'submitted');
    assert.equal(log.tasks.length, 2);
    assert.equal(log.hoursWorked, 7.5);

    const verifiedLog = await online.verifyWorkLog(adminUser, log.id, {
      status: 'verified',
      adminFeedback: 'PR reviewed and merged. Excellent progress.',
    });
    assert.equal(verifiedLog.status, 'verified');
    assert.equal(verifiedLog.adminFeedback, 'PR reviewed and merged. Excellent progress.');
  });
});
