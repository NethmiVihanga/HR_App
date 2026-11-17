import { inBackground } from '../utils/background.js';

/**
 * Live updates for serverless hosting, where no WebSocket can stay open.
 * Each "something changed" event is sent as a silent Firebase Cloud
 * Messaging data message to the phones of the people who should hear it.
 * The app re-fetches what it shows, exactly as with the WebSocket hub, and
 * nothing appears in the notification shade.
 *
 * Same audiences as the WebSocket hub (see hub.js):
 *   'default' → all admins + the affected user
 *   'user'    → only the affected user
 *   'admins'  → only admins
 *   'all'     → everyone
 */
export function createPushHub({ store, messaging }) {
  async function adminIds() {
    const admins = await store.find('users', [['role', '==', 'admin']]);
    return admins.filter((u) => u.status === 'active').map((u) => u.id);
  }

  async function devicesFor(audience, userId) {
    if (audience === 'all') return store.list('deviceTokens');
    let ids = [];
    if (audience === 'user') ids = [userId];
    else if (audience === 'admins') ids = await adminIds();
    else ids = [...(await adminIds()), userId];
    ids = [...new Set(ids.filter(Boolean))];
    const lists = await Promise.all(ids.map((id) => store.find('deviceTokens', [['userId', '==', id]])));
    return lists.flat();
  }

  async function deliver(type, userId, audience) {
    const tokens = [...new Set((await devicesFor(audience, userId)).map((d) => d.token))];
    const data = { live: '1', type, userId: userId ?? '', at: new Date().toISOString() };
    // FCM takes at most 500 tokens per call.
    for (let i = 0; i < tokens.length; i += 500) {
      await messaging.sendEachForMulticast({
        tokens: tokens.slice(i, i + 500),
        data,
        // A stale "something changed" is useless; the app refreshes on open.
        android: { priority: 'normal', ttl: 60_000 },
      });
    }
  }

  return {
    publish(type, { userId = null, audience = 'default' } = {}) {
      return inBackground(() => deliver(type, userId, audience), 'live');
    },
    add() {},
    remove() {},
    forEach() {},
    size: 0,
  };
}
