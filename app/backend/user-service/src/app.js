import express from 'express';

// Builds the API application (port 8080).
// Routes are added in the next steps.
export function createApp() {
  const app = express();
  app.disable('x-powered-by');      // do not reveal "Express"
  app.use(express.json({ limit: '10kb' }));  // parse JSON bodies, reject huge ones

  return app;
}
