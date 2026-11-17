export class StoreConflictError extends Error {
  constructor(message = 'Document already exists.') {
    super(message);
    this.name = 'StoreConflictError';
  }
}

export class StoreNotFoundError extends Error {
  constructor(message = 'Document not found.') {
    super(message);
    this.name = 'StoreNotFoundError';
  }
}
