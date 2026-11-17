import { WebSocketServer } from 'ws';

/**
 * Live updates at ws://<host>/ws?token=<jwt>. The token is checked during the
 * HTTP upgrade, so unauthenticated sockets are never accepted.
 */
export function attachRealtime(server, { hub, authenticate }) {
  const wss = new WebSocketServer({ noServer: true });

  server.on('upgrade', async (req, socket, head) => {
    const url = new URL(req.url, 'http://localhost');
    if (url.pathname !== '/ws') return socket.destroy();

    let user;
    try {
      user = await authenticate(url.searchParams.get('token') ?? '');
    } catch {
      socket.write('HTTP/1.1 401 Unauthorized\r\nConnection: close\r\n\r\n');
      return socket.destroy();
    }

    wss.handleUpgrade(req, socket, head, (ws) => {
      const client = { ws, userId: user.id, role: user.role, alive: true };
      hub.add(client);
      ws.on('pong', () => (client.alive = true));
      ws.on('close', () => hub.remove(client));
      ws.on('error', () => hub.remove(client));
      ws.send(JSON.stringify({ type: 'hello', userId: user.id, at: new Date().toISOString() }));
    });
  });

  // Drop connections that stop answering pings (phones going offline etc.).
  const heartbeat = setInterval(() => {
    hub.forEach((c) => {
      if (!c.alive) {
        hub.remove(c);
        return c.ws.terminate();
      }
      c.alive = false;
      c.ws.ping();
    });
  }, 30_000);
  heartbeat.unref();

  return wss;
}
