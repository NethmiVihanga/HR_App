import { AppError } from '../utils/app-error.js';

/** Requires `Authorization: Bearer <jwt>` for an active user; sets req.user. */
export const requireAuth = (auth) => async (req, _res, next) => {
  const [scheme, token] = (req.get('authorization') ?? '').split(' ');
  if (scheme !== 'Bearer' || !token) {
    throw AppError.unauthorized('Missing access token.', 'TOKEN_MISSING');
  }
  req.user = await auth.authenticate(token);
  next();
};

export const requireRole = (role) => (req, _res, next) => {
  if (req.user?.role !== role) {
    throw AppError.forbidden('You do not have permission to do that.', 'FORBIDDEN');
  }
  next();
};
