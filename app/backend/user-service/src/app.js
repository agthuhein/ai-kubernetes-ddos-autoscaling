import express from 'express';
import { authRoutes } from './routes/authRoutes.js';
import { userRoutes } from './routes/userRoutes.js';
import { errorHandler, notFoundHandler } from './middleware/errorHandler.js';
import { metricsMiddleware } from './middleware/metrics.js';

export function createApp() {
  const app = express();
  app.disable('x-powered-by');
  app.use(metricsMiddleware);
  app.use(express.json({ limit: '10kb' }));

  // routes
  app.use(authRoutes);
  app.use(userRoutes);

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}
