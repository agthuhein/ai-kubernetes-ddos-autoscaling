import client from 'prom-client';

export const registry = new client.Registry();
registry.setDefaultLabels({ application: 'user-service' });

client.collectDefaultMetrics({ register: registry });

const httpRequests = new client.Histogram({
  name: 'http_server_requests_seconds',
  help: 'HTTP requests handled by the API, by method, route and status',
  labelNames: ['method', 'uri', 'status'],
  buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10],
  registers: [registry],
});

export function metricsMiddleware(req, res, next) {
  const stopTimer = httpRequests.startTimer();

  res.on('finish', () => {
    const uri = req.route ? req.route.path : 'UNMATCHED';
    stopTimer({ method: req.method, uri, status: res.statusCode });
  });

  next();
}
