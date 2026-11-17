import { createHash, randomInt } from 'node:crypto';
import bcrypt from 'bcryptjs';

import { StoreConflictError } from '../db/errors.js';
import { sendQuietly } from '../mail/mailer.js';
import { welcomeTemplate } from '../mail/templates.js';
import { AppError } from '../utils/app-error.js';
import { addDays, addMonths } from '../utils/dates.js';

// No 0/O/1/I so codes are easy to read aloud.
const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const emailKey = (email) => createHash('sha256').update(email).digest('hex');

export const LOCK_AFTER_FAILURES = 5;
export const LOCK_MINUTES = 15;

function generateEmployeeCode() {
  let code = '';
  for (let i = 0; i < 6; i++) code += CODE_ALPHABET[randomInt(CODE_ALPHABET.length)];
  return `I4M-${code}`;
}

/** Interns work unpaid for a fixed period; permanent staff are paid monthly. */
export const INTERNSHIP_MONTHS = 6;
export const isIntern = (u) => u.employmentType === 'intern';

/** Last day of an internship: join date + 6 months - 1 day. */
export const internshipEnd = (u) =>
  isIntern(u) && u.joinDate ? addDays(addMonths(u.joinDate, INTERNSHIP_MONTHS), -1) : null;

/** Attendance, leave and payroll apply to active employees (not admin accounts). */
export const isTracked = (u) => u.role === 'employee' && u.status === 'active';

/** Accounts created before email verification existed count as verified. */
export const isEmailVerified = (u) => u.emailVerified !== false;

/** The full profile a user (or an admin) may see. Never includes secrets. */
export function toPublicUser(u) {
  return {
    id: u.id,
    fullName: u.fullName,
    email: u.email,
    emailVerified: isEmailVerified(u),
    phone: u.phone ?? null,
    department: u.department ?? null,
    designation: u.designation ?? null,
    role: u.role,
    status: u.status,
    employmentType: u.employmentType ?? 'permanent',
    internshipEnd: internshipEnd(u),
    // Employees confirm their real join date once (accounts made before
    // sign-up asked for it are prompted after they sign in).
    joinDateConfirmed: u.role === 'admin' || u.joinDateConfirmed === true,
    avatarVersion: u.avatarVersion ?? null,
    employeeCode: u.employeeCode,
    joinDate: u.joinDate ?? null,
    basicSalary: u.basicSalary ?? 0,
    allowance: u.allowance ?? 0,
    createdAt: u.createdAt ?? null,
    lastLoginAt: u.lastLoginAt ?? null,
  };
}

/** What colleagues may see about each other (no salary). */
export const toDirectoryEntry = (u) => ({
  id: u.id,
  fullName: u.fullName,
  email: u.email,
  phone: u.phone ?? null,
  department: u.department ?? null,
  designation: u.designation ?? null,
  employeeCode: u.employeeCode,
  role: u.role,
  employmentType: u.employmentType ?? 'permanent',
  avatarVersion: u.avatarVersion ?? null,
});

const byName = (a, b) => a.fullName.localeCompare(b.fullName);

/**
 * users/{id}         → profile, role, status, salary, passwordHash, security state
 * userEmails/{sha}   → { uid }  unique-email guard, written in the same batch
 */
export function createUsersService({ store, hub, clock, bcryptRounds, mailer }) {
  const now = () => clock().toISOString();

  const findById = (id) => store.get('users', id);

  async function findByEmail(email) {
    const [user] = await store.find('users', [['email', '==', email]]);
    return user ?? null;
  }

  async function mustGet(id) {
    const user = await findById(id);
    if (!user) throw AppError.notFound('Employee not found.');
    return user;
  }

  async function createUser({ password, ...data }) {
    const id = store.newId('users');
    const createdAt = now();
    const doc = {
      fullName: data.fullName,
      email: data.email,
      emailVerified: data.emailVerified ?? true,
      phone: data.phone ?? null,
      department: data.department ?? null,
      designation: data.designation ?? null,
      role: data.role ?? 'employee',
      status: data.status ?? 'pending',
      employmentType: data.employmentType ?? 'permanent',
      joinDateConfirmed: data.joinDate != null,
      joinDate: data.joinDate ?? null,
      basicSalary: data.basicSalary ?? 0,
      allowance: data.allowance ?? 0,
      employeeCode: generateEmployeeCode(),
      passwordHash: await bcrypt.hash(password, bcryptRounds),
      passwordChangedAt: createdAt,
      failedLogins: 0,
      lockedUntil: null,
      createdAt,
      updatedAt: createdAt,
      lastLoginAt: null,
    };
    try {
      await store.batch([
        { op: 'create', col: 'userEmails', id: emailKey(doc.email), data: { uid: id, createdAt } },
        { op: 'create', col: 'users', id, data: doc },
      ]);
    } catch (err) {
      if (err instanceof StoreConflictError) {
        throw AppError.conflict('An account with this email already exists.', 'EMAIL_TAKEN');
      }
      throw err;
    }
    if (doc.emailVerified) hub.publish('employee', { userId: id });
    return { id, ...doc };
  }

  /** HR adds someone directly: active straight away, and they get a welcome email. */
  async function createByAdmin(data) {
    const user = await createUser({ ...data, status: 'active', emailVerified: true });
    sendQuietly(mailer, { to: user.email, ...welcomeTemplate(user) });
    return user;
  }

  /** Deletes an account and its email guard (used for never-verified sign-ups). */
  async function remove(user) {
    await store.batch([
      { op: 'delete', col: 'users', id: user.id },
      { op: 'delete', col: 'userEmails', id: emailKey(user.email) },
    ]);
  }

  async function list({ status, q } = {}) {
    let users = (await store.list('users')).filter(isEmailVerified);
    if (status) users = users.filter((u) => u.status === status);
    if (q) {
      const needle = q.toLowerCase();
      users = users.filter((u) =>
        [u.fullName, u.email, u.employeeCode, u.department, u.designation]
          .filter(Boolean)
          .some((v) => v.toLowerCase().includes(needle)),
      );
    }
    return users.sort(byName).map(toPublicUser);
  }

  async function update(actor, id, patch) {
    await mustGet(id);
    const demotesSelf =
      actor.id === id &&
      ((patch.role && patch.role !== 'admin') || (patch.status && patch.status !== 'active'));
    if (demotesSelf) {
      throw AppError.conflict(
        'You cannot remove your own admin access or deactivate your own account.',
        'SELF_LOCKOUT',
      );
    }
    // Interns are unpaid: switching someone to intern clears their pay.
    const pay = patch.employmentType === 'intern' ? { basicSalary: 0, allowance: 0 } : {};
    const confirmed = patch.joinDate ? { joinDateConfirmed: true } : {};
    await store.update('users', id, { ...patch, ...pay, ...confirmed, updatedAt: now() });
    hub.publish('employee', { userId: id });
    return toPublicUser(await findById(id));
  }

  /** An employee sets their real join date once; after that only HR can. */
  async function confirmJoinDate(id, joinDate, today) {
    const user = await mustGet(id);
    if (user.joinDateConfirmed === true) {
      throw AppError.conflict('Your join date is already set. Ask HR to change it.', 'JOIN_DATE_SET');
    }
    if (joinDate > today) throw AppError.validation("Your join date can't be in the future.");
    await store.update('users', id, { joinDate, joinDateConfirmed: true, updatedAt: now() });
    hub.publish('employee', { userId: id });
    return toPublicUser(await findById(id));
  }

  /**
   * A self-registered account becomes an active employee as soon as its email
   * is verified; there is no HR approval step. HR can fill in the job title
   * and pay later from People.
   */
  async function activateVerified(id, { joinDate }) {
    const user = await mustGet(id);
    await store.update('users', id, {
      emailVerified: true,
      emailVerifiedAt: user.emailVerifiedAt ?? now(),
      ...(user.status === 'pending' ? { status: 'active', activatedAt: now() } : {}),
      joinDate: user.joinDate ?? joinDate,
      updatedAt: now(),
    });
    hub.publish('employee', { userId: id });
    return findById(id);
  }

  /** Sets a new password and signs the user out everywhere else. */
  async function setPassword(id, password) {
    await mustGet(id);
    await store.update('users', id, {
      passwordHash: await bcrypt.hash(password, bcryptRounds),
      passwordChangedAt: now(),
      failedLogins: 0,
      lockedUntil: null,
      updatedAt: now(),
    });
  }

  async function changePassword(user, currentPassword, newPassword) {
    if (!(await bcrypt.compare(currentPassword, user.passwordHash))) {
      throw new AppError(422, 'WRONG_PASSWORD', 'Your current password is incorrect.');
    }
    if (currentPassword === newPassword) {
      throw AppError.validation('Choose a password different from your current one.');
    }
    await setPassword(user.id, newPassword);
  }

  /** Counts a wrong password; returns true when this failure locks the account. */
  async function recordFailedLogin(user) {
    const failures = (user.failedLogins ?? 0) + 1;
    const locks = failures >= LOCK_AFTER_FAILURES;
    await store.update('users', user.id, {
      failedLogins: locks ? 0 : failures,
      lockedUntil: locks ? new Date(clock().getTime() + LOCK_MINUTES * 60_000).toISOString() : user.lockedUntil ?? null,
    });
    return locks;
  }

  const recordLogin = (id) => store.update('users', id, { lastLoginAt: now(), failedLogins: 0, lockedUntil: null });

  async function updateProfile(user, patch) {
    await store.update('users', user.id, { ...patch, updatedAt: now() });
    hub.publish('employee', { userId: user.id });
    return toPublicUser(await findById(user.id));
  }

  async function activeEmployees() {
    return (await store.find('users', [['status', '==', 'active']])).filter(isTracked).sort(byName);
  }

  async function activeAdmins() {
    return (await store.find('users', [['status', '==', 'active']])).filter((u) => u.role === 'admin');
  }

  async function directory() {
    return (await store.find('users', [['status', '==', 'active']])).sort(byName).map(toDirectoryEntry);
  }

  return {
    findById,
    findByEmail,
    mustGet,
    createUser,
    createByAdmin,
    remove,
    list,
    update,
    activateVerified,
    confirmJoinDate,
    setPassword,
    changePassword,
    recordFailedLogin,
    recordLogin,
    updateProfile,
    activeEmployees,
    activeAdmins,
    directory,
  };
}
