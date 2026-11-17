// Serverless entry for Vercel: the whole API runs as one function, so the app
// works without any PC switched on. Live updates reach phones as silent
// Firebase messages instead of a WebSocket (serverless functions cannot keep
// one open). The normal long-running server is src/server.js.
import { waitUntil } from '@vercel/functions';

import { buildApi } from '../src/bootstrap.js';
import { setBackgroundRunner } from '../src/utils/background.js';

// Keep the function alive until emails and pushes sent after the reply finish.
setBackgroundRunner(waitUntil);

const { app } = await buildApi({ live: 'push', checkConnections: false, trustProxy: 1 });

export default app;
