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
