/**
 * Picks the document store from DB_DRIVER. firebase-admin is imported lazily
 * so the memory driver (tests, quick demos) needs no Firebase credentials.
 */
export async function createStore({ dbDriver }) {
  if (dbDriver === 'memory') {
    const { MemoryStore } = await import('./memory-store.js');
    return new MemoryStore();
  }
  if (dbDriver === 'firestore') {
    const [{ getDb }, { FirestoreStore }] = await Promise.all([
      import('../config/firebase.js'),
      import('./firestore-store.js'),
    ]);
    return new FirestoreStore(getDb());
  }
  throw new Error(`Unknown DB_DRIVER "${dbDriver}". Use "firestore" or "memory".`);
}
