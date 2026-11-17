import { createHash } from 'node:crypto';

/**
 * In-app notifications plus phone push notifications.
 *
 * notifications/{id}  → { userId, title, body, type, read, createdAt }
 * deviceTokens/{sha}  → { userId, token, platform, updatedAt }   (one per phone)
 *
 * Every notification is stored (so the bell in the app shows it, live) and,
 * when a push sender is configured, also sent to the person's phones so it
 * appears in the notification shade even when the app is closed.
 */
export function createNotificationsService({ store, hub, clock, users, push = nullPush }) {
  const now = () => clock().toISOString();
  const tokenId = (token) => createHash('sha256').update(token).digest('hex');

  async function registerDevice(userId, token, platform = 'android') {
    await store.set('deviceTokens', tokenId(token), { userId, token, platform, updatedAt: now() });
  }

  async function removeDevice(token) {
    await store.delete('deviceTokens', tokenId(token));
  }

  async function tokensFor(userIds) {
    const wanted = new Set(userIds);
    // Single-field query per user keeps Firestore free of composite indexes.
    const lists = await Promise.all([...wanted].map((id) => store.find('deviceTokens', [['userId', '==', id]])));
    return lists.flat();
  }

  /**
   * Notify these people. Never throws: a failed push must not break the
   * action that triggered it.
   */
  async function send(userIds, { title, body, type = 'general' }) {
    const ids = [...new Set(userIds.filter(Boolean))];
    if (ids.length === 0) return;
    try {
      const createdAt = now();
      await store.batch(
        ids.map((userId) => ({
          op: 'create',
          col: 'notifications',
          id: store.newId('notifications'),
          data: { userId, title, body, type, read: false, createdAt },
        })),
      );
      for (const userId of ids) hub.publish('notification', { userId, audience: 'user' });

      const devices = await tokensFor(ids);
      if (devices.length === 0) return;
      const dead = await push.send(
        devices.map((d) => d.token),
        { title, body, data: { type } },
      );
      // Forget phones that uninstalled the app or signed out.
      await Promise.all((dead ?? []).map((token) => removeDevice(token)));
    } catch (err) {
      console.error('[notify] failed:', err.message);
    }
  }

  async function toAdmins(message) {
    return send((await users.activeAdmins()).map((u) => u.id), message);
  }

  async function toEveryone(message, { except } = {}) {
    const people = await store.find('users', [['status', '==', 'active']]);
    return send(
      people.map((u) => u.id).filter((id) => id !== except),
      message,
    );
  }

  /** Phone push only (no bell entry), e.g. for chat messages. */
  async function pushTo(userIds, { title, body, type = 'general' }) {
    try {
      const devices = await tokensFor(userIds);
      if (devices.length === 0) return;
      const dead = await push.send(
        devices.map((d) => d.token),
        { title, body, data: { type } },
      );
      await Promise.all((dead ?? []).map((token) => removeDevice(token)));
    } catch (err) {
      console.error('[notify] push failed:', err.message);
    }
  }

  async function pushToEveryone(message, { except } = {}) {
    const people = await store.find('users', [['status', '==', 'active']]);
    return pushTo(
      people.map((u) => u.id).filter((id) => id !== except),
      message,
    );
  }

  async function list(userId, limit = 50) {
    const all = await store.find('notifications', [['userId', '==', userId]]);
    all.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    return { notifications: all.slice(0, limit), unread: all.filter((n) => !n.read).length };
  }

  async function markRead(userId, id) {
    const mine = await store.find('notifications', [['userId', '==', userId]]);
    const targets = mine.filter((n) => !n.read && (!id || n.id === id));
    if (targets.length > 0) {
      await store.batch(targets.map((n) => ({ op: 'update', col: 'notifications', id: n.id, data: { read: true } })));
    }
    hub.publish('notification', { userId, audience: 'user' });
    return list(userId);
  }

  return { registerDevice, removeDevice, send, toAdmins, toEveryone, pushTo, pushToEveryone, list, markRead };
}

/** Push sender that does nothing (tests, or no Firebase). */
export const nullPush = { send: async () => [] };

/** Push sender that records messages (tests). */
export function createMemoryPush() {
  const sent = [];
  return { sent, send: async (tokens, message) => (sent.push({ tokens, ...message }), []) };
}

/**
 * Firebase Cloud Messaging sender. Shows a system notification on Android
 * even when the app is closed. Returns tokens that are no longer valid.
 */
export function createFcmPush(messaging) {
  return {
    async send(tokens, { title, body, data }) {
      const res = await messaging.sendEachForMulticast({
        tokens,
        notification: { title, body },
        data,
        android: {
          priority: 'high',
          notification: { channelId: 'i4matrix_updates', sound: 'default' },
        },
      });
      return res.responses
        .map((r, i) => (r.success ? null : { token: tokens[i], code: r.error?.code }))
        .filter(
          (r) =>
            r &&
            ['messaging/registration-token-not-registered', 'messaging/invalid-registration-token'].includes(r.code),
        )
        .map((r) => r.token);
    },
  };
}
