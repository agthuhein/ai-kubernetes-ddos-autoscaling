// SeatSurge HTTP flood, LOIC-LIKE variant (LUCID test recordings test-c/d): a NEW TCP connection for every request.
// Same requests, rates and safety check as ss-attack-flood.js (which is unchanged and
// used by Exp 2-5); the only difference is noConnectionReuse: true (no keep-alive),
// like the LOIC / HOIC tools in the public datasets LUCID was trained on.
//
// LAB USE ONLY: this script refuses to run against anything except the
// SeatSurge gateway inside the local kind cluster (*.svc.cluster.local).
//
// What a typical application-layer (layer 7) flood bot does:
//   - no login, no think time, as many requests as it is told to send
//   - hits the PUBLIC pages that need the database:
//       50%  GET /api/events?page=<random>       (event list)
//       40%  GET /api/events/<random id>         (event details)
//       10%  GET /api/events/search?q=<random>   (search with random text,
//                                                 so nothing can be cached)
//   - opens a new connection for every request (no keep-alive), like LOIC/HOIC
// Every request is a valid HTTP request - only the volume is malicious.
//
// Traffic shape (ramping arrival rate):
//   0 -> RATE req/s over RAMP seconds, hold RATE until DURATION, then stop.
//
// Env: RATE 800, RAMP 180, DURATION 300 (seconds, including the ramp),
//      MAXVU 1500, BASE_URL http://gateway.seatsurge.svc.cluster.local
import http from 'k6/http';

const BASE_URL = __ENV.BASE_URL || 'http://gateway.seatsurge.svc.cluster.local';
const RATE = Number(__ENV.RATE || 800);
const RAMP = Number(__ENV.RAMP || 180);
const DURATION = Number(__ENV.DURATION || 300);
const MAXVU = Number(__ENV.MAXVU || 1500);

// Safety: only our own app inside the lab cluster.
if (!/^http:\/\/[a-z0-9.-]+\.svc\.cluster\.local(:\d+)?$/.test(BASE_URL)) {
  throw new Error(`refusing to attack ${BASE_URL}: lab use only (*.svc.cluster.local)`);
}

const stages = [];
if (RAMP > 0) stages.push({ target: RATE, duration: `${RAMP}s` });
if (DURATION > RAMP) stages.push({ target: RATE, duration: `${DURATION - RAMP}s` });

export const options = {
  noConnectionReuse: true,          // LOIC-like: new connection per request
  scenarios: {
    flood: {
      executor: 'ramping-arrival-rate',
      startRate: RAMP > 0 ? 0 : RATE,
      timeUnit: '1s',
      stages,
      preAllocatedVUs: Math.min(Math.max(50, Math.ceil(RATE / 4)), MAXVU),
      maxVUs: MAXVU,
    },
  },
  discardResponseBodies: true,
  summaryTrendStats: ['avg', 'p(50)', 'p(90)', 'p(95)', 'p(99)', 'max'],
  tags: { traffic: 'attack', profile: 'http-flood-noreuse' },
  // no raw URLs in the metrics (random ids would create thousands of series)
  systemTags: ['status', 'method', 'name', 'scenario', 'expected_response'],
};

const rand = (min, max) => Math.floor(Math.random() * (max - min + 1)) + min;
const params = (name) => ({ tags: { name }, timeout: '10s' });

function randomText() {
  const letters = 'abcdefghijklmnopqrstuvwxyz';
  let s = '';
  for (let i = 0; i < rand(3, 8); i++) s += letters[rand(0, 25)];
  return s;
}

export default function () {
  const p = Math.random();
  if (p < 0.5) {
    http.get(`${BASE_URL}/api/events?page=${rand(0, 99)}&size=20`, params('GET /api/events'));
  } else if (p < 0.9) {
    http.get(`${BASE_URL}/api/events/${rand(1, 2000)}`, params('GET /api/events/{id}'));
  } else {
    http.get(`${BASE_URL}/api/events/search?q=${randomText()}&size=20`, params('GET /api/events/search'));
  }
}
