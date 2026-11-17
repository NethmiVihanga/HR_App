import { createServer } from 'node:http';

import { env } from './config/env.js';
import { buildApi } from './bootstrap.js';
import { attachRealtime } from './realtime/ws.js';

// A normal long-running server: live updates go over WebSocket at /ws.
// (Serverless hosting uses api/index.js instead.)
const { app, services, hub } = await buildApi({ live: 'socket' });

const server = createServer(app);
attachRealtime(server, { hub, authenticate: services.auth.authenticate });

server.listen(env.port, () => {
  console.log(`✓  i4MatrixHR API on http://localhost:${env.port}  (live updates: ws://localhost:${env.port}/ws)`);
});

for (const signal of ['SIGINT', 'SIGTERM']) {
  process.on(signal, () => {
    console.log(`\n${signal} received, shutting down…`);
    server.close(() => process.exit(0));
  });
}
