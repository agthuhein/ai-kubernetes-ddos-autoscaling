import http from 'k6/http';

const BASE_URL = __ENV.BASE_URL || 'http://gateway.seatsurge.svc.cluster.local';
const RATE = Number(__ENV.RATE || 800);
const RAMP = Number(__ENV.RAMP || 180);
const DURATION = Number(__ENV.DURATION || 300);
const MAXVU = Number(__ENV.MAXVU || 1500);
const PASSWORD = 'SeatSurge#2026';

// Safety: only our own app inside the lab cluster.
if (!/^http:\/\/[a-z0-9.-]+\.svc\.cluster\.local(:\d+)?$/.test(BASE_URL)) {
  throw new Error(`refusing to attack ${BASE_URL}: lab use only (*.svc.cluster.local)`);
}

const stages = [];
if (RAMP > 0) stages.push({ target: RATE, duration: `${RAMP}s` });
if (DURATION > RAMP) stages.push({ target: RATE, duration: `${DURATION - RAMP}s` });

export const options = {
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
  tags: { traffic: 'attack', profile: 'http-flood-mixed' },
  systemTags: ['status', 'method', 'name', 'scenario', 'expected_response'],
};

const WORDS = ['rock', 'jazz', 'night', 'live', 'tour', 'festival', 'band', 'show', 'opera', 'comedy'];
const rand = (min, max) => Math.floor(Math.random() * (max - min + 1)) + min;
const get = (path, name, headers) => http.get(`${BASE_URL}${path}`, { headers, tags: { name }, timeout: '10s' });

// login once per VU, like a legit visitor
let token = null;
function authHeaders() {
  if (!token) {
    const res = http.post(
      `${BASE_URL}/api/auth/login`,
      JSON.stringify({ email: `user${rand(1, 1000)}@seatsurge.test`, password: PASSWORD }),
      { headers: { 'Content-Type': 'application/json' }, tags: { name: 'POST /api/auth/login' },
        timeout: '10s', responseType: 'text' },
    );
    if (res.status !== 200) return null;
    token = res.json('token');
  }
  return { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' };
}

function myAccount() {
  const headers = authHeaders();
  if (!headers) return;
  if (Math.random() < 0.5) get('/api/users/me', 'GET /api/users/me', headers);
  else get('/api/bookings?page=0&size=10', 'GET /api/bookings', headers);
}

function buyTicket() {
  const headers = authHeaders();
  if (!headers) return;
  const res = http.post(`${BASE_URL}/api/bookings`, JSON.stringify({ eventId: rand(1, 2000), quantity: 1 }),
    { headers, tags: { name: 'POST /api/bookings' }, timeout: '10s', responseType: 'text',
      responseCallback: http.expectedStatuses(201, 409) });
  if (res.status !== 201) return;
  http.del(`${BASE_URL}/api/bookings/${res.json('id')}`, null,
    { headers, tags: { name: 'DELETE /api/bookings/{id}' }, timeout: '10s' });
}

export default function () {
  const p = Math.random();
  if (p < 0.45) get(`/api/events?page=${rand(0, 19)}&size=20`, 'GET /api/events');
  else if (p < 0.75) get(`/api/events/${rand(1, 2000)}`, 'GET /api/events/{id}');
  else if (p < 0.85) get(`/api/events/search?q=${WORDS[rand(0, WORDS.length - 1)]}&size=20`, 'GET /api/events/search');
  else if (p < 0.93) get('/api/venues', 'GET /api/venues');
  else if (p < 0.98) myAccount();
  else buyTicket();
}
