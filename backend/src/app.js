import cors from 'cors';
import express from 'express';
import helmet from 'helmet';
import morgan from 'morgan';

import { errorHandler, notFound } from './middleware/error-handler.js';
import { adminRoutes } from './routes/admin.routes.js';
import { authRoutes } from './routes/auth.routes.js';
import { companyRoutes } from './routes/company.routes.js';
import { meRoutes } from './routes/me.routes.js';

export function createApp({
  services,
  corsOrigins = '*',
  rateLimitPerWindow = 20,
  logRequests = true,
  isProduction = false,
  live = 'socket',
  trustProxy,
}) {
  const app = express();
  // Behind a host's proxy (Vercel), so rate limits see each person's real IP.
  if (trustProxy !== undefined) app.set('trust proxy', trustProxy);

  app.use(helmet());
  app.use(cors({ origin: corsOrigins }));
  app.use(express.json({ limit: '15mb' }));
  if (logRequests) app.use(morgan(isProduction ? 'combined' : 'dev'));

  app.get('/api/health', (_req, res) => {
    // `live` tells the app how live updates arrive: WebSocket or silent push.
    res.json({ status: 'ok', service: 'i4matrixhr-api', live, time: new Date().toISOString() });
  });

  app.use('/api/auth', authRoutes(services, { rateLimitPerWindow }));
  app.use('/api/me', meRoutes(services));
  app.use('/api/admin', adminRoutes(services));
  app.use('/api', companyRoutes(services));

  app.use(notFound);
  app.use(errorHandler);
  return app;
}
