import dotenv from 'dotenv';

dotenv.config({ quiet: true });

const nodeEnv = process.env.NODE_ENV ?? 'development';
const isProduction = nodeEnv === 'production';

function readJwtSecret() {
  const secret = process.env.JWT_SECRET;
  if (!secret) {
    throw new Error(
      'JWT_SECRET is not set. Copy .env.example to .env and set a long random value.',
    );
  }
  if (isProduction && (secret.length < 32 || secret.startsWith('change-me'))) {
    throw new Error('JWT_SECRET must be a random string of at least 32 characters in production.');
  }
  return secret;
}

function readCorsOrigins() {
  const raw = (process.env.CORS_ORIGINS ?? '*').trim();
  if (raw === '*') return '*';
  return raw
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);
}

function readMail() {
  const driver = (process.env.MAIL_DRIVER ?? (process.env.SMTP_HOST ? 'smtp' : 'console')).toLowerCase();
  if (driver === 'smtp' && (!process.env.SMTP_HOST || !process.env.SMTP_USER || !process.env.SMTP_PASS)) {
    throw new Error('MAIL_DRIVER=smtp needs SMTP_HOST, SMTP_USER and SMTP_PASS in .env.');
  }
  if (isProduction && driver !== 'smtp') {
    throw new Error('Set MAIL_DRIVER=smtp in production so verification codes are actually emailed.');
  }
  const port = Number(process.env.SMTP_PORT ?? 465);
  return {
    driver,
    host: process.env.SMTP_HOST,
    port,
    secure: (process.env.SMTP_SECURE ?? String(port === 465)) === 'true',
    user: process.env.SMTP_USER,
    pass: process.env.SMTP_PASS,
    from: process.env.MAIL_FROM || `i4Matrix <${process.env.SMTP_USER ?? 'no-reply@localhost'}>`,
  };
}

export const env = Object.freeze({
  nodeEnv,
  isProduction,
  port: Number(process.env.PORT ?? 4000),
  jwtSecret: readJwtSecret(),
  jwtExpiresIn: process.env.JWT_EXPIRES_IN ?? '7d',
  dbDriver: (process.env.DB_DRIVER ?? 'firestore').toLowerCase(),
  firebaseServiceAccountPath: process.env.FIREBASE_SERVICE_ACCOUNT_PATH || undefined,
  firebaseServiceAccountJson: process.env.FIREBASE_SERVICE_ACCOUNT_JSON || undefined,
  firebaseProjectId: process.env.FIREBASE_PROJECT_ID || undefined,
  corsOrigins: readCorsOrigins(),
  bcryptRounds: Number(process.env.BCRYPT_ROUNDS ?? 12),
  authRateLimit: Number(process.env.AUTH_RATE_LIMIT ?? 20),
  loginAlerts: (process.env.LOGIN_ALERTS ?? 'true') === 'true',
  // Secret code people type to sign up as an admin. Empty = admin sign-up is off.
  adminSignupCode: (process.env.ADMIN_SIGNUP_CODE ?? '').trim() || undefined,
  mail: Object.freeze(readMail()),
});
