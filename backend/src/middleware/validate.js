import { AppError } from '../utils/app-error.js';

function check(schema, value) {
  const result = schema.safeParse(value);
  if (!result.success) {
    const details = result.error.issues.map((issue) => ({
      field: issue.path.join('.'),
      message: issue.message,
    }));
    throw AppError.validation(details[0]?.message ?? 'Invalid request.', details);
  }
  return result.data;
}

/** Validates and normalises req.body against a zod schema. */
export const validateBody = (schema) => (req, _res, next) => {
  req.body = check(schema, req.body ?? {});
  next();
};

/** Validates a single route/query value, e.g. a month or date in the URL. */
export const validValue = (schema, value) => check(schema, value);
