/** An error with an HTTP status and a stable machine-readable code. */
export class AppError extends Error {
  constructor(status, code, message, details) {
    super(message);
    this.name = 'AppError';
    this.status = status;
    this.code = code;
    this.details = details;
  }

  static unauthorized(message, code = 'UNAUTHORIZED') {
    return new AppError(401, code, message);
  }

  static forbidden(message, code = 'FORBIDDEN') {
    return new AppError(403, code, message);
  }

  static notFound(message, code = 'NOT_FOUND') {
    return new AppError(404, code, message);
  }

  static conflict(message, code = 'CONFLICT') {
    return new AppError(409, code, message);
  }

  static validation(message, details) {
    return new AppError(422, 'VALIDATION_ERROR', message, details);
  }
}
