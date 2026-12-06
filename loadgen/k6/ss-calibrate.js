// SeatSurge calibration: how many requests per second can ONE pod handle?
//
// Sends traffic in steps (e.g. 20, 40, 80 ... 400 req/s, 45 s each) and
// prints one table row per step: achieved req/s, P50/P90/P95/P99, errors.
// The last step that is still "OK" is the pod's capacity; the HPA target
// is set to about 50% of it (same rule as the Bookinfo pilot).
//
// Run it with:  make calibrate SVC=event   (add PROFILE=users for the full mix)
//
// Environment (all optional):
//   PROFILE  browse | users      browse = event-service reads only,
//                                users  = the full experiment mix (ss-users.js)
//   LEVELS   20,40,80,...,400    req/s steps
//   STEP     45                  seconds per step
//   WARMUP   30                  seconds of warm-up at the first level (JVM JIT)
//   P95_LIMIT_MS 250            a step is "OK" only if P95 stays below this
import http from 'k6/http';
import { check } from 'k6';

const BASE = __ENV.BASE_URL || 'http://gateway.seatsurge.svc.cluster.local';
const PROFILE = __ENV.PROFILE || 'browse';
const LEVELS = (__ENV.LEVELS || '20,40,80,120,160,200,300,400')
  .split(',')
  .map(Number);
const STEP = Number(__ENV.STEP || 45);
const WARMUP = Number(__ENV.WARMUP || 30);
const P95_LIMIT_MS = Number(__ENV.P95_LIMIT_MS || 250);

// --- one scenario per step, started one after another ----------------------
const scenarios = {
  warmup: {
    executor: 'constant-arrival-rate',
    rate: LEVELS[0],
    timeUnit: '1s',
    duration: `${WARMUP}s`,
    preAllocatedVUs: 10,
    maxVUs: 100,
    tags: { level: 'warmup' },
  },
};
// Thresholds that always pass: they only make k6 keep per-step numbers
// (sub-metrics) so handleSummary() can print them.
const thresholds = {};

LEVELS.forEach((rate, i) => {
  scenarios[`l${rate}`] = {
    executor: 'constant-arrival-rate',
    rate,
    timeUnit: '1s',
    duration: `${STEP}s`,
    startTime: `${WARMUP + i * STEP}s`,
    gracefulStop: '5s',
    preAllocatedVUs: 10,
    maxVUs: Math.min(rate * 3, 1000), // too few VUs -> dropped iterations = overload
    tags: { level: String(rate) },
  };
  thresholds[`http_req_duration{level:${rate}}`] = ['max>=0'];
  thresholds[`http_req_failed{level:${rate}}`] = ['rate>=0'];
  thresholds[`http_reqs{level:${rate}}`] = ['count>=0'];
  thresholds[`dropped_iterations{scenario:l${rate}}`] = ['count>=0'];
});

export const options = {
  scenarios,
  thresholds,
  // Reuse connections like real browsers (HTTP keep-alive). Spreading load
  // over event-service pods is done by Nginx in the gateway, not by k6.
  // (New connection per request ran out of local ports at ~470 req/s.)
  noVUConnectionReuse: false,
  discardResponseBodies: true,
  summaryTrendStats: ['avg', 'p(50)', 'p(90)', 'p(95)', 'p(99)', 'max'],
  tags: { traffic: 'legit', profile: 'calibrate' },
  // keep the URL out of the metrics (2000 event ids = 2000 Prometheus series)
  systemTags: ['status', 'method', 'name', 'scenario', 'expected_response'],
};

// --- traffic profiles -------------------------------------------------------
const WORDS = [
  'rock',
  'jazz',
  'night',
  'live',
  'tour',
  'festival',
  'band',
  'show',
  'opera',
  'comedy',
];
const rand = (min, max) => Math.floor(Math.random() * (max - min + 1)) + min;
const params = (name) => ({ tags: { name }, timeout: '10s' });

// browse = the public event-service endpoints a visitor uses
function browse() {
  const p = Math.random();
  let res;
  if (p < 0.45) {
    res = http.get(
      `${BASE}/api/events?page=${rand(0, 19)}&size=20`,
      params('GET /api/events'),
    );
  } else if (p < 0.8) {
    res = http.get(
      `${BASE}/api/events/${rand(1, 2000)}`,
      params('GET /api/events/{id}'),
    );
  } else if (p < 0.9) {
    const q = WORDS[rand(0, WORDS.length - 1)];
    res = http.get(
      `${BASE}/api/events/search?q=${q}&size=20`,
      params('GET /api/events/search'),
    );
  } else {
    res = http.get(`${BASE}/api/venues`, params('GET /api/venues'));
  }
  check(res, { 'status 200': (r) => r.status === 200 });
}

// users = the SAME mix as all experiments (loadgen/k6/ss-users.js): browsing plus
// login (once per VU), "my account" and buy + cancel a ticket. Use this to
// calibrate the HPA target for the traffic the experiments really send.
const PASSWORD = 'SeatSurge#2026';
let token = null;

function authHeaders() {
  if (!token) {
    const res = http.post(
      `${BASE}/api/auth/login`,
      JSON.stringify({
        email: `user${rand(1, 1000)}@seatsurge.test`,
        password: PASSWORD,
      }),
      {
        headers: { 'Content-Type': 'application/json' },
        tags: { name: 'POST /api/auth/login' },
        timeout: '10s',
        responseType: 'text',
      },
    );
    check(res, { 'status 200': (r) => r.status === 200 });
    if (res.status !== 200) return null;
    token = res.json('token');
  }
  return {
    Authorization: `Bearer ${token}`,
    'Content-Type': 'application/json',
  };
}

function users() {
  const p = Math.random();
  if (p < 0.93) {
    // 93% browsing (same split as ss-users.js)
    const q = p / 0.93;
    let res;
    if (q < 0.45 / 0.93)
      res = http.get(
        `${BASE}/api/events?page=${rand(0, 19)}&size=20`,
        params('GET /api/events'),
      );
    else if (q < 0.75 / 0.93)
      res = http.get(
        `${BASE}/api/events/${rand(1, 2000)}`,
        params('GET /api/events/{id}'),
      );
    else if (q < 0.85 / 0.93)
      res = http.get(
        `${BASE}/api/events/search?q=${WORDS[rand(0, WORDS.length - 1)]}&size=20`,
        params('GET /api/events/search'),
      );
    else res = http.get(`${BASE}/api/venues`, params('GET /api/venues'));
    check(res, { 'status 200': (r) => r.status === 200 });
    return;
  }
  const headers = authHeaders();
  if (!headers) return;
  if (p < 0.98) {
    // 5% my account
    const [path, name] =
      Math.random() < 0.5
        ? ['/api/users/me', 'GET /api/users/me']
        : ['/api/bookings?page=0&size=10', 'GET /api/bookings'];
    const res = http.get(`${BASE}${path}`, {
      headers,
      tags: { name },
      timeout: '10s',
    });
    check(res, { 'status 200': (r) => r.status === 200 });
    return;
  }
  // 2% buy a ticket, then cancel it again
  const res = http.post(
    `${BASE}/api/bookings`,
    JSON.stringify({ eventId: rand(1, 2000), quantity: 1 }),
    {
      headers,
      tags: { name: 'POST /api/bookings' },
      timeout: '10s',
      responseType: 'text',
      responseCallback: http.expectedStatuses(201, 409),
    },
  );
  check(res, { 'status 200': (r) => r.status === 201 || r.status === 409 });
  if (res.status !== 201) return;
  const del = http.del(`${BASE}/api/bookings/${res.json('id')}`, null, {
    headers,
    tags: { name: 'DELETE /api/bookings/{id}' },
    timeout: '10s',
  });
  check(del, { 'status 200': (r) => r.status === 204 });
}

const PROFILES = { browse, users };
if (!PROFILES[PROFILE]) throw new Error(`unknown PROFILE '${PROFILE}'`);

export default function () {
  PROFILES[PROFILE]();
}

// --- result table -------------------------------------------------------------
export function handleSummary(data) {
  const m = data.metrics;
  const val = (key, stat) =>
    m[key] && m[key].values[stat] !== undefined ? m[key].values[stat] : NaN;
  const ms = (x) =>
    Number.isNaN(x)
      ? '-'
      : x < 1000
        ? `${x.toFixed(0)} ms`
        : `${(x / 1000).toFixed(2)} s`;
  const pad = (s, n) => String(s).padStart(n);

  let capacity = 0;
  let stillOk = true;
  const rows = LEVELS.map((rate) => {
    const d = `http_req_duration{level:${rate}}`;
    const achieved = (val(`http_reqs{level:${rate}}`, 'count') || 0) / STEP;
    const errors = val(`http_req_failed{level:${rate}}`, 'rate') || 0;
    const dropped = val(`dropped_iterations{scenario:l${rate}}`, 'count') || 0;
    const p95 = val(d, 'p(95)');
    const ok = achieved >= 0.95 * rate && errors < 0.01 && p95 < P95_LIMIT_MS;
    if (ok && stillOk) capacity = rate;
    if (!ok) stillOk = false;
    return [
      pad(rate, 6),
      pad(achieved.toFixed(0), 8),
      pad(ms(val(d, 'p(50)')), 9),
      pad(ms(val(d, 'p(90)')), 9),
      pad(ms(p95), 9),
      pad(ms(val(d, 'p(99)')), 9),
      pad(`${(errors * 100).toFixed(1)}%`, 7),
      pad(dropped, 7),
      ok ? '  OK' : '  overloaded',
    ].join(' ');
  });

  const target = Math.max(10, Math.round((capacity * 0.5) / 10) * 10);
  const lines = [
    '',
    `=== CALIBRATION (profile=${PROFILE}, ${STEP}s per step) ===`,
    ' target achieved       P50       P90       P95       P99  errors dropped  verdict',
    '  req/s    req/s',
    ...rows,
    '',
    `"OK" = achieved >= 95% of target, errors < 1%, P95 < ${P95_LIMIT_MS} ms`,
    capacity > 0
      ? `Capacity of one pod: about ${capacity} req/s  ->  suggested HPA target: ${target} req/s per pod (50%)`
      : 'Capacity: below the first step - lower LEVELS and run again',
    '=== END ===',
    '',
  ];
  return { stdout: lines.join('\n') };
}
