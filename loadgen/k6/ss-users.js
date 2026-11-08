// SeatSurge legitimate users (runs on the legit-load node).
//
// Each iteration = one visitor action, so RATE is about "requests per second":
//   45%  home page        GET /api/events?page=..
//   30%  event details    GET /api/events/{id}
//   10%  search           GET /api/events/search?q=..
//    8%  venues           GET /api/venues
//    5%  my account       GET /api/users/me  or  GET /api/bookings   (JWT)
//    2%  buy a ticket     POST /api/bookings, then DELETE it again    (JWT)
//                         (cancelling keeps the seat count stable between runs)
// About 85% of requests go to event-service, the rest to user/booking-service.
// A visitor (VU) logs in once, the first time it needs a token
// (user1..user1000@seatsurge.test, password from the seed script).
//
// Traffic shape (ramping arrival rate):
//   starts at BASE req/s -> RAMP_UP to RATE -> HOLD -> RAMP_DOWN to BASE
//   BASE = RATE gives a constant rate.
//
// Env: RATE 100, BASE (=RATE), RAMP_UP 0, HOLD 300, RAMP_DOWN 0 (seconds),
//      MAXVU 1000, BASE_URL http://gateway.seatsurge.svc.cluster.local
import http from 'k6/http';
import { check } from 'k6';

const BASE_URL = __ENV.BASE_URL || 'http://gateway.seatsurge.svc.cluster.local';
const RATE = Number(__ENV.RATE || 100);
const BASE = Number(__ENV.BASE || RATE);
const RAMP_UP = Number(__ENV.RAMP_UP || 0);
const HOLD = Number(__ENV.HOLD || 300);
const RAMP_DOWN = Number(__ENV.RAMP_DOWN || 0);
const MAXVU = Number(__ENV.MAXVU || 1000);
const PASSWORD = 'SeatSurge#2026';

const stages = [];
if (RAMP_UP > 0) stages.push({ target: RATE, duration: `${RAMP_UP}s` });
stages.push({ target: RATE, duration: `${HOLD}s` });
if (RAMP_DOWN > 0) stages.push({ target: BASE, duration: `${RAMP_DOWN}s` });

export const options = {
  scenarios: {
    users: {
      executor: 'ramping-arrival-rate',
      startRate: RAMP_UP > 0 ? BASE : RATE,
      timeUnit: '1s',
      stages,
      preAllocatedVUs: Math.min(Math.max(20, Math.ceil(RATE / 4)), MAXVU),
      maxVUs: MAXVU,
    },
  },
  // Reuse connections like real browsers (HTTP keep-alive). Spreading load
  // over event-service pods is done by Nginx in the gateway, not by k6.
  // (New connection per request ran out of local ports at ~470 req/s.)
  noVUConnectionReuse: false,
  discardResponseBodies: true,
  summaryTrendStats: ['avg', 'p(50)', 'p(90)', 'p(95)', 'p(99)', 'max'],
  tags: { traffic: 'legit', profile: 'browse' },
  // no raw URLs in the metrics (2000 event ids would be 2000 series)
  systemTags: ['status', 'method', 'name', 'scenario', 'expected_response'],
};

const WORDS = ['rock', 'jazz', 'night', 'live', 'tour', 'festival', 'band', 'show', 'opera', 'comedy'];
const rand = (min, max) => Math.floor(Math.random() * (max - min + 1)) + min;

function get(path, name) {
  const res = http.get(`${BASE_URL}${path}`, { tags: { name }, timeout: '10s' });
  check(res, { [`${name} 200`]: (r) => r.status === 200 });
}

// --- login once per visitor (VU) --------------------------------------------
let token = null;

function authHeaders() {
  if (!token) {
    const res = http.post(
      `${BASE_URL}/api/auth/login`,
      JSON.stringify({ email: `user${rand(1, 1000)}@seatsurge.test`, password: PASSWORD }),
      { headers: { 'Content-Type': 'application/json' }, tags: { name: 'POST /api/auth/login' },
        timeout: '10s', responseType: 'text' },
    );
    check(res, { 'login 200': (r) => r.status === 200 });
    if (res.status !== 200) return null;
    token = res.json('token');
  }
  return { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' };
}

function myAccount() {
  const headers = authHeaders();
  if (!headers) return;
  const [path, name] = Math.random() < 0.5
    ? ['/api/users/me', 'GET /api/users/me']
    : ['/api/bookings?page=0&size=10', 'GET /api/bookings'];
  const res = http.get(`${BASE_URL}${path}`, { headers, tags: { name }, timeout: '10s' });
  check(res, { [`${name} 200`]: (r) => r.status === 200 });
}

function buyTicket() {
  const headers = authHeaders();
  if (!headers) return;
  const res = http.post(
    `${BASE_URL}/api/bookings`,
    JSON.stringify({ eventId: rand(1, 2000), quantity: 1 }),
    { headers, tags: { name: 'POST /api/bookings' }, timeout: '10s', responseType: 'text',
      responseCallback: http.expectedStatuses(201, 409) },   // 409 = sold out (normal)
  );
  check(res, { 'book 201/409': (r) => r.status === 201 || r.status === 409 });
  if (res.status !== 201) return;
  const del = http.del(`${BASE_URL}/api/bookings/${res.json('id')}`, null,
    { headers, tags: { name: 'DELETE /api/bookings/{id}' }, timeout: '10s' });
  check(del, { 'cancel 204': (r) => r.status === 204 });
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
