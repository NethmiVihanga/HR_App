/**
 * Fan-out of change notifications to connected WebSocket clients.
 * Messages carry no data, only "what changed"; clients re-fetch what they show.
 *
 * audience:
 *   'default' → all admins + the affected user (userId)
 *   'user'    → only the affected user
 *   'admins'  → only admins
 *   'all'     → everyone signed in
 */
export function createHub() {
  const clients = new Set();

  function publish(type, { userId = null, audience = 'default' } = {}) {
    const message = JSON.stringify({ type, userId, at: new Date().toISOString() });
    for (const c of clients) {
      const isAdmin = c.role === 'admin';
      const isOwner = userId != null && c.userId === userId;
      const send =
        audience === 'all' ||
        (audience === 'admins' && isAdmin) ||
        (audience === 'user' && isOwner) ||
        (audience === 'default' && (isAdmin || isOwner));
      if (send && c.ws.readyState === 1) c.ws.send(message);
    }
  }

  return {
    add: (client) => clients.add(client),
    remove: (client) => clients.delete(client),
    forEach: (fn) => clients.forEach(fn),
    get size() {
      return clients.size;
    },
    publish,
  };
}

/** A hub that drops everything — handy for scripts and unit tests. */
export const nullHub = { publish() {}, add() {}, remove() {}, forEach() {}, size: 0 };
