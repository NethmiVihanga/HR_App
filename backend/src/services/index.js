import { createMemoryMailer } from '../mail/mailer.js';
import { nullHub } from '../realtime/hub.js';
import { checkEmailDomain as dnsCheckEmailDomain } from '../utils/email-domain.js';
import { createAttendanceService } from './attendance.service.js';
import { createAvatarsService } from './avatars.service.js';
import { createChatService } from './chat.service.js';
import { createAuthService } from './auth.service.js';
import { createAnnouncementsService, createHolidaysService } from './calendar.service.js';
import { createDashboardService } from './dashboard.service.js';
import { createLeaveService } from './leave.service.js';
import { createLettersService } from './letters.service.js';
import { createNotificationsService, nullPush } from './notifications.service.js';
import { wireNotifications } from './notify.wiring.js';
import { createPayrollService } from './payroll.service.js';
import { createSettingsService } from './settings.service.js';
import { createUsersService } from './users.service.js';
import { createVerificationService } from './verification.service.js';
import { createOnlineWorkService } from './online-work.service.js';

/**
 * Wires every service together. `clock`, `mailer` and `checkEmailDomain` are
 * injectable so tests can control time, read sent emails and skip DNS.
 */
export function createServices({
  store,
  hub = nullHub,
  clock = () => new Date(),
  mailer = createMemoryMailer(),
  checkEmailDomain = dnsCheckEmailDomain,
  loginAlerts = true,
  adminSignupCode,
  push = nullPush,
  jwtSecret,
  jwtExpiresIn = '7d',
  bcryptRounds = 12,
}) {
  const base = { store, hub, clock };
  const settings = createSettingsService(base);
  const holidays = createHolidaysService(base);
  const announcements = createAnnouncementsService(base);
  const users = createUsersService({ ...base, bcryptRounds, mailer });
  const verification = createVerificationService({ store, clock, secret: jwtSecret });
  const auth = createAuthService({
    users,
    verification,
    mailer,
    settings,
    clock,
    jwtSecret,
    jwtExpiresIn,
    bcryptRounds,
    checkEmailDomain,
    loginAlerts,
    adminSignupCode,
  });
  const leave = createLeaveService({ ...base, settings, holidays });
  const attendance = createAttendanceService({ ...base, settings, holidays, users });
  const onlineWork = createOnlineWorkService({ ...base, settings, users, attendance });
  const payroll = createPayrollService({ ...base, settings, users, attendance });
  const letters = createLettersService({ ...base, settings, users, mailer });
  const notifications = createNotificationsService({ ...base, users, push });
  wireNotifications({ notifications, leave, letters, payroll, holidays, announcements, attendance, auth });
  const avatars = createAvatarsService(base);
  const chat = createChatService({ ...base, users, notifications });
  const dashboard = createDashboardService({
    ...base,
    settings,
    attendance,
    onlineWork,
    leave,
    payroll,
    announcements,
  });
  return {
    avatars,
    chat,
    notifications,
    letters,
    settings,
    holidays,
    announcements,
    users,
    auth,
    leave,
    attendance,
    onlineWork,
    payroll,
    dashboard,
    checkEmailDomain,
  };
}
