import { FieldPath } from 'firebase-admin/firestore';

import { StoreConflictError, StoreNotFoundError } from './errors.js';

const ALREADY_EXISTS = 6;
const NOT_FOUND = 5;
const BATCH_LIMIT = 450; // Firestore allows 500 writes per batch

/** Firestore Timestamps (from older documents) become ISO strings. */
function normalize(value) {
  if (value && typeof value.toDate === 'function') return value.toDate().toISOString();
  if (Array.isArray(value)) return value.map(normalize);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, normalize(v)]));
  }
  return value;
}

const toDoc = (snap) => (snap.exists ? { id: snap.id, ...normalize(snap.data()) } : null);
const strip = ({ id: _id, ...data }) => data;

function mapError(err) {
  if (err?.code === ALREADY_EXISTS) return new StoreConflictError();
  if (err?.code === NOT_FOUND) return new StoreNotFoundError();
  return err;
}

/**
 * Document store backed by Cloud Firestore.
 * All queries use single-field filters or document-id ranges, so no composite
 * indexes need to be created in the Firebase console.
 */
export class FirestoreStore {
  constructor(db) {
    this.db = db;
  }

  newId(col) {
    return this.db.collection(col).doc().id;
  }

  async ping() {
    await this.db.collection('settings').limit(1).get();
  }

  async get(col, id) {
    return toDoc(await this.db.collection(col).doc(id).get());
  }

  async list(col) {
    return (await this.db.collection(col).get()).docs.map(toDoc);
  }

  async find(col, filters) {
    let q = this.db.collection(col);
    for (const [field, op, value] of filters) q = q.where(field, op, value);
    return (await q.get()).docs.map(toDoc);
  }

  async findIdRange(col, startId, endId) {
    const snap = await this.db
      .collection(col)
      .where(FieldPath.documentId(), '>=', startId)
      .where(FieldPath.documentId(), '<=', endId)
      .get();
    return snap.docs.map(toDoc);
  }

  async create(col, id, data) {
    const ref = id ? this.db.collection(col).doc(id) : this.db.collection(col).doc();
    try {
      await ref.create(strip(data));
    } catch (err) {
      throw mapError(err);
    }
    return ref.id;
  }

  async set(col, id, data) {
    await this.db.collection(col).doc(id).set(strip(data));
  }

  async update(col, id, patch) {
    try {
      await this.db.collection(col).doc(id).update(strip(patch));
    } catch (err) {
      throw mapError(err);
    }
  }

  async delete(col, id) {
    await this.db.collection(col).doc(id).delete();
  }

  /** ops: [{ op: 'create'|'set'|'update'|'delete', col, id, data }] — atomic up to 450 ops. */
  async batch(ops) {
    for (let i = 0; i < ops.length; i += BATCH_LIMIT) {
      const batch = this.db.batch();
      for (const { op, col, id, data } of ops.slice(i, i + BATCH_LIMIT)) {
        const ref = this.db.collection(col).doc(id);
        if (op === 'delete') batch.delete(ref);
        else batch[op](ref, strip(data));
      }
      try {
        await batch.commit();
      } catch (err) {
        throw mapError(err);
      }
    }
  }
}
