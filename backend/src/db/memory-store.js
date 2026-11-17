import { randomUUID } from 'node:crypto';

import { StoreConflictError, StoreNotFoundError } from './errors.js';

const OPS = {
  '==': (a, b) => a === b,
  '!=': (a, b) => a !== b,
  '<': (a, b) => a < b,
  '<=': (a, b) => a <= b,
  '>': (a, b) => a > b,
  '>=': (a, b) => a >= b,
  in: (a, b) => b.includes(a),
};

const clean = ({ id: _id, ...data }) =>
  structuredClone(Object.fromEntries(Object.entries(data).filter(([, v]) => v !== undefined)));

/** In-process store with the same behaviour as FirestoreStore. Tests and demos only. */
export class MemoryStore {
  #cols = new Map();

  #col(name) {
    if (!this.#cols.has(name)) this.#cols.set(name, new Map());
    return this.#cols.get(name);
  }

  newId() {
    return randomUUID().replaceAll('-', '').slice(0, 20);
  }

  async ping() {}

  async get(col, id) {
    const doc = this.#col(col).get(id);
    return doc ? { id, ...structuredClone(doc) } : null;
  }

  async list(col) {
    return [...this.#col(col)].map(([id, doc]) => ({ id, ...structuredClone(doc) }));
  }

  async find(col, filters) {
    return (await this.list(col)).filter((doc) =>
      filters.every(([field, op, value]) => OPS[op](doc[field], value)),
    );
  }

  async findIdRange(col, startId, endId) {
    return (await this.list(col)).filter((d) => d.id >= startId && d.id <= endId);
  }

  async create(col, id, data) {
    id ??= this.newId();
    if (this.#col(col).has(id)) throw new StoreConflictError();
    this.#col(col).set(id, clean(data));
    return id;
  }

  async set(col, id, data) {
    this.#col(col).set(id, clean(data));
  }

  async update(col, id, patch) {
    const c = this.#col(col);
    if (!c.has(id)) throw new StoreNotFoundError();
    c.set(id, { ...c.get(id), ...clean(patch) });
  }

  async delete(col, id) {
    this.#col(col).delete(id);
  }

  async batch(ops) {
    for (const { op, col, id } of ops) {
      if (op === 'create' && this.#col(col).has(id)) throw new StoreConflictError();
      if (op === 'update' && !this.#col(col).has(id)) throw new StoreNotFoundError();
    }
    for (const { op, col, id, data } of ops) await this[op](col, id, data);
  }
}
