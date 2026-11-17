import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';

import { requireAuth } from '../middleware/auth.js';
import { validateBody } from '../middleware/validate.js';
import { toPublicUser } from '../services/users.service.js';
import {
  emailOnlySchema,
  loginSchema,
  registerSchema,
  resetPasswordWithCodeSchema,
  verifyEmailSchema,
} from '../validation/schemas.js';

/** "i4MatrixHR app · Android" from our app, or a best guess from the browser UA. */
function describeClient(req) {
  const app = req.get('x-client');
  if (app) return app.slice(0, 80);
  const ua = req.get('user-agent') ?? '';
  const browser = /Edg\//.test(ua) ? 'Edge' : /Chrome\//.test(ua) ? 'Chrome' : /Firefox\//.test(ua) ? 'Firefox' : /Safari\//.test(ua) ? 'Safari' : null;
  const os = /Android/.test(ua) ? 'Android' : /iPhone|iPad/.test(ua) ? 'iOS' : /Windows/.test(ua) ? 'Windows' : /Mac OS/.test(ua) ? 'macOS' : /Linux/.test(ua) ? 'Linux' : null;
  return [browser, os].filter(Boolean).join(' on ') || 'Unknown device';
}

const meta = (req) => ({ ip: req.ip ?? 'unknown', device: describeClient(req) });

export function authRoutes({ auth }, { rateLimitPerWindow }) {
  const router = Router();

  // Brute-force protection for every credential and code endpoint (per IP, 15 min).
  const limiter = rateLimit({
    windowMs: 15 * 60 * 1000,
    limit: rateLimitPerWindow,
    standardHeaders: 'draft-8',
    legacyHeaders: false,
    message: {
      error: { code: 'RATE_LIMITED', message: 'Too many attempts. Please wait a few minutes and try again.' },
    },
  });

  /** POST /api/auth/register → 201 { user, verification }  — a code is emailed */
  router.post('/register', limiter, validateBody(registerSchema), async (req, res) => {
    res.status(201).json(await auth.register(req.body));
  });

  /** POST /api/auth/verify-email { email, code } → { user } */
  router.post('/verify-email', limiter, validateBody(verifyEmailSchema), async (req, res) => {
    res.json({ user: await auth.verifyEmail(req.body) });
  });

  /** POST /api/auth/resend-verification { email } → { verification } */
  router.post('/resend-verification', limiter, validateBody(emailOnlySchema), async (req, res) => {
    res.json({ verification: await auth.resendVerification(req.body.email) });
  });

  /** POST /api/auth/login → { token, user } */
  router.post('/login', limiter, validateBody(loginSchema), async (req, res) => {
    res.json(await auth.login(req.body, meta(req)));
  });

  /** POST /api/auth/forgot-password { email } → always 200 (no account discovery) */
  router.post('/forgot-password', limiter, validateBody(emailOnlySchema), async (req, res) => {
    res.json({ verification: await auth.forgotPassword(req.body.email) });
  });

  /** POST /api/auth/reset-password { email, code, newPassword } */
  router.post('/reset-password', limiter, validateBody(resetPasswordWithCodeSchema), async (req, res) => {
    await auth.resetPassword(req.body);
    res.json({ ok: true });
  });

  /** GET /api/auth/me → { user } */
  router.get('/me', requireAuth(auth), (req, res) => {
    res.json({ user: toPublicUser(req.user) });
  });

  return router;
}
