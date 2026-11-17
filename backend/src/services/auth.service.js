import { createHash, timingSafeEqual } from 'node:crypto';

import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';

import { sendOrFail, sendQuietly } from '../mail/mailer.js';
import {
  lockedTemplate,
  loginAlertTemplate,
  newRegistrationTemplate,
  passwordChangedTemplate,
  resetPasswordTemplate,
  verifyEmailTemplate,
} from '../mail/templates.js';
import { AppError } from '../utils/app-error.js';
import { zonedNow } from '../utils/dates.js';
import { CODE_TTL_MINUTES } from './verification.service.js';
import { isEmailVerified, LOCK_MINUTES, toPublicUser } from './users.service.js';

const ISSUER = 'i4matrix-hr';

/**
 * Sign-up, sign-in and account recovery.
 *
 *   register → emailed code → verify-email (account is active) → login
 *   forgot-password → emailed code → reset-password (signs out every device)
 *
 * meta = { ip, device } describes the request for security emails.
 */
export function createAuthService({
  users,
  verification,
  mailer,
  settings,
  clock,
  jwtSecret,
  jwtExpiresIn,
  bcryptRounds,
  checkEmailDomain,
  loginAlerts = true,
  adminSignupCode,
}) {
  // Compared against when the email is unknown, so a miss costs the same time
  // as a wrong password and can't be used to discover registered emails.
  let dummyHash;
  const getDummyHash = async () => (dummyHash ??= await bcrypt.hash('i4matrix-dummy', bcryptRounds));

  const nowSeconds = () => Math.floor(clock().getTime() / 1000);

  const sign = (user) =>
    jwt.sign({ role: user.role, iat: nowSeconds() }, jwtSecret, {
      subject: user.id,
      issuer: ISSUER,
      expiresIn: jwtExpiresIn,
      algorithm: 'HS256',
    });

  async function when() {
    const { timezone } = await settings.get();
    return new Intl.DateTimeFormat('en-GB', { timeZone: timezone, dateStyle: 'medium', timeStyle: 'short' }).format(clock());
  }

  async function today() {
    const { timezone } = await settings.get();
    return zonedNow(timezone, clock()).date;
  }

  const alreadyVerified = () =>
    new AppError(409, 'ALREADY_VERIFIED', 'This email is already verified. You can sign in now.');

  /** Verified email → active employee straight away (no HR approval). */
  async function activate(user) {
    return users.activateVerified(user.id, { joinDate: await today() });
  }

  async function sendCode(purpose, user) {
    const issued = await verification.issue(purpose, user.email);
    const template = purpose === 'verify_email' ? verifyEmailTemplate : resetPasswordTemplate;
    await sendOrFail(mailer, {
      to: user.email,
      ...template({ name: user.fullName, code: issued.code, minutes: CODE_TTL_MINUTES }),
    });
    return { email: user.email, expiresInSeconds: issued.expiresInSeconds, resendInSeconds: issued.resendInSeconds };
  }

  // ---- Registration --------------------------------------------------------
  /** Constant-time check of the company's admin sign-up code. */
  function checkAdminCode(given) {
    const a = createHash('sha256').update(String(adminSignupCode ?? '')).digest();
    const b = createHash('sha256').update(String(given ?? '')).digest();
    if (!adminSignupCode) {
      throw AppError.forbidden('Admin sign-up is turned off. Ask an existing admin to make you an admin.', 'ADMIN_SIGNUP_OFF');
    }
    if (!timingSafeEqual(a, b)) {
      throw new AppError(403, 'INVALID_ADMIN_CODE', "That admin code isn't right. Ask HR for the company admin code.", {
        field: 'adminCode',
      });
    }
  }

  async function register({
    fullName,
    email,
    password,
    phone,
    department,
    role = 'employee',
    adminCode,
    employmentType = 'permanent',
    joinDate,
  }) {
    if (role === 'admin') checkAdminCode(adminCode);
    if (role === 'employee' && !joinDate) {
      throw AppError.validation('Enter the date you joined i4Matrix.', { field: 'joinDate' });
    }
    if (joinDate && joinDate > (await today())) {
      throw AppError.validation("Your join date can't be in the future.", { field: 'joinDate' });
    }
    await checkEmailDomain(email);

    // An address that was never verified may have been typed by someone else —
    // let the real owner register it.
    const existing = await users.findByEmail(email);
    if (existing && !isEmailVerified(existing)) await users.remove(existing);

    const user = await users.createUser({
      fullName,
      email,
      password,
      phone,
      department,
      role,
      employmentType: role === 'admin' ? 'permanent' : employmentType,
      joinDate: joinDate ?? null,
      status: 'pending',
      emailVerified: false,
    });
    try {
      const verificationInfo = await sendCode('verify_email', user);
      return { user: toPublicUser(user), verification: verificationInfo };
    } catch (err) {
      await users.remove(user); // keep no half-created account if the code can't be sent
      throw err;
    }
  }

  async function resendVerification(email) {
    const user = await users.findByEmail(email);
    if (user && isEmailVerified(user)) throw alreadyVerified();
    if (!user) {
      throw AppError.validation('There is no account waiting for email verification with this address.');
    }
    return sendCode('verify_email', user);
  }

  async function verifyEmail({ email, code }) {
    const user = await users.findByEmail(email);
    // e.g. the first attempt worked but the phone gave up waiting for the reply
    if (user && isEmailVerified(user)) throw alreadyVerified();
    if (!user) throw new AppError(400, 'CODE_EXPIRED', 'This code has expired. Please request a new one.');
    await verification.consume('verify_email', email, code);
    const active = await activate(user);
    for (const admin of await users.activeAdmins()) {
      sendQuietly(mailer, { to: admin.email, ...newRegistrationTemplate(active) });
    }
    return toPublicUser(active);
  }

  // ---- Sign-in -----------------------------------------------------------------
  async function login({ email, password }, meta = {}) {
    let user = await users.findByEmail(email);

    if (user?.lockedUntil && Date.parse(user.lockedUntil) > clock().getTime()) {
      const minutes = Math.ceil((Date.parse(user.lockedUntil) - clock().getTime()) / 60_000);
      throw new AppError(
        429,
        'ACCOUNT_LOCKED',
        `Too many incorrect passwords. Try again in ${minutes} minute${minutes === 1 ? '' : 's'}, or reset your password.`,
      );
    }

    const valid = await bcrypt.compare(password, user?.passwordHash ?? (await getDummyHash()));
    if (!user || !valid) {
      if (user && (await users.recordFailedLogin(user))) {
        sendQuietly(mailer, {
          to: user.email,
          ...lockedTemplate({ name: user.fullName, minutes: LOCK_MINUTES, when: await when(), ip: meta.ip ?? 'unknown' }),
        });
      }
      throw AppError.unauthorized('Incorrect email or password.', 'INVALID_CREDENTIALS');
    }

    if (!isEmailVerified(user)) {
      // Send a fresh code so they can finish verifying straight away.
      let info = null;
      try {
        info = await sendCode('verify_email', user);
      } catch (err) {
        if (err.code !== 'CODE_COOLDOWN') throw err;
      }
      throw new AppError(403, 'EMAIL_NOT_VERIFIED', 'Please verify your email first. We sent a code to your inbox.', {
        email: user.email,
        resendInSeconds: info?.resendInSeconds ?? 60,
      });
    }
    // Verified accounts from before sign-up stopped needing HR approval.
    if (user.status === 'pending') user = await activate(user);
    if (user.status !== 'active') {
      throw AppError.forbidden('This account is deactivated. Please contact your HR administrator.', 'ACCOUNT_DISABLED');
    }

    await users.recordLogin(user.id);
    if (loginAlerts) {
      sendQuietly(mailer, {
        to: user.email,
        ...loginAlertTemplate({
          name: user.fullName,
          when: await when(),
          device: meta.device ?? 'Unknown device',
          ip: meta.ip ?? 'unknown',
        }),
      });
    }
    return { token: sign(user), user: toPublicUser(user) };
  }

  // ---- Password recovery --------------------------------------------------------
  /** Always answers the same way, so it can't be used to discover accounts. */
  async function forgotPassword(email) {
    const user = await users.findByEmail(email);
    if (user && user.status !== 'inactive' && isEmailVerified(user)) {
      try {
        await sendCode('reset_password', user);
      } catch (err) {
        if (err.code !== 'CODE_COOLDOWN') throw err;
      }
    }
    return { email, resendInSeconds: 60, expiresInSeconds: CODE_TTL_MINUTES * 60 };
  }

  async function resetPassword({ email, code, newPassword }) {
    const user = await users.findByEmail(email);
    if (!user || user.status === 'inactive' || !isEmailVerified(user)) {
      throw new AppError(400, 'CODE_EXPIRED', 'This code has expired. Please request a new one.');
    }
    await verification.consume('reset_password', email, code);
    await users.setPassword(user.id, newPassword);
    sendQuietly(mailer, { to: user.email, ...passwordChangedTemplate({ name: user.fullName, when: await when() }) });
  }

  /** Signed-in password change: other devices are signed out, this one gets a new token. */
  async function changePassword(user, currentPassword, newPassword) {
    await users.changePassword(user, currentPassword, newPassword);
    sendQuietly(mailer, { to: user.email, ...passwordChangedTemplate({ name: user.fullName, when: await when() }) });
    return sign(user);
  }

  /** Resolves a bearer token to the current, active user record. */
  async function authenticate(token) {
    let payload;
    try {
      payload = jwt.verify(token, jwtSecret, {
        issuer: ISSUER,
        algorithms: ['HS256'],
        clockTimestamp: nowSeconds(),
      });
    } catch {
      throw AppError.unauthorized('Your session has expired. Please sign in again.', 'TOKEN_INVALID');
    }
    const user = await users.findById(payload.sub);
    if (!user || user.status !== 'active') {
      throw AppError.unauthorized('Your session is no longer valid. Please sign in again.', 'SESSION_INVALID');
    }
    // Tokens issued before the latest password change are no longer valid.
    if (user.passwordChangedAt && payload.iat < Math.floor(Date.parse(user.passwordChangedAt) / 1000)) {
      throw AppError.unauthorized('Your password was changed. Please sign in again.', 'SESSION_INVALID');
    }
    return user;
  }

  /** Existing employees confirm their real join date once. */
  async function confirmJoinDate(userId, joinDate) {
    return users.confirmJoinDate(userId, joinDate, await today());
  }

  return {
    confirmJoinDate,
    register,
    resendVerification,
    verifyEmail,
    login,
    forgotPassword,
    resetPassword,
    changePassword,
    authenticate,
  };
}
