import express from 'express';
import { pingDatabase } from './db.js';

// Health checks (and later metrics) on their own port (9090),
// separate from the API port - same idea as event-service.
export function createManagementApp() {
  const app = express();
  app.disable('x-powered-by');

  // Liveness: the process is running. No database check on purpose.
  app.get('/health/live', (req, res) => {
    res.json({ status: 'UP' });
  });

  // Readiness: we can serve requests -> the database must be reachable.
  app.get('/health/ready', async (req, res) => {
    try {
      await pingDatabase();
      res.json({ status: 'UP', db: 'UP' });
    } catch (err) {
      res
        .status(503)
        .json({ status: 'DOWN', db: 'DOWN', reason: err.code ?? err.message });
    }
  });

  return app;
}
