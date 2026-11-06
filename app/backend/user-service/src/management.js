import express from 'express';
import { pingDatabase } from './db.js';
import { registry } from './middleware/metrics.js';

export function createManagementApp() {
  const app = express();
  app.disable('x-powered-by');

  app.get('/health/live', (req, res) => {
    res.json({ status: 'UP' });
  });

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

  app.get('/metrics', async (req, res) => {
    res.set('Content-Type', registry.contentType);
    res.send(await registry.metrics());
  });

  return app;
}
