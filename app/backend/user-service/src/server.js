import { config } from './config.js';
import { createApp } from './app.js';
import { createManagementApp } from './management.js';
import { pool } from './db.js';

// Start the API (8080) and the management server (9090).
const apiServer = createApp().listen(config.port, () => {
  console.log(`user-service API listening on port ${config.port}`);
});

const managementServer = createManagementApp().listen(config.managementPort, () => {
  console.log(`user-service health/metrics listening on port ${config.managementPort}`);
});

// Graceful shutdown: Kubernetes sends SIGTERM before stopping a pod.
// Finish running requests, close DB connections, then exit.
function shutdown(signal) {
  console.log(`${signal} received, shutting down...`);
  apiServer.close(() => {
    managementServer.close(async () => {
      await pool.end();
      process.exit(0);
    });
  });
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
