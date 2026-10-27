// Legitimate baseline traffic: a steady, moderate stream of page views with
// human-like pauses. This is the "normal load" scenario and the background
// that the flash-crowd and mixed scenarios build on.
//
// Rate and duration come from env vars so one script serves every run:
//   RATE      requests per second                (default 30)
//   DURATION  how long to hold the rate          (default 5m)
//   PREALLOC  pre-allocated VUs                   (default 50)
//   MAXVU     max VUs                             (default 200)
//
// Example (local): k6 run -e RATE=30 -e DURATION=3m loadgen/k6/users-normal.js

import { sleep } from 'k6';
import { viewProductPage } from './lib/common.js';

const RATE = parseInt(__ENV.RATE || '30', 10);
const DURATION = __ENV.DURATION || '5m';
const PREALLOC = parseInt(__ENV.PREALLOC || '50', 10);
const MAXVU = parseInt(__ENV.MAXVU || '200', 10);

export const options = {
  scenarios: {
    normal_users: {
      executor: 'constant-arrival-rate',
      rate: RATE,
      timeUnit: '1s',
      duration: DURATION,
      preAllocatedVUs: PREALLOC,
      maxVUs: MAXVU,
      tags: { traffic: 'legit', profile: 'normal' },
    },
  },
  // Flag the run bad if legitimate users get errors or slow responses.
  thresholds: {
    'http_req_failed{endpoint:productpage}': ['rate<0.01'],
    'http_req_duration{endpoint:productpage}': ['p(95)<800'],
  },
};

export default function () {
  viewProductPage();
  // Think time: a real reader pauses between page views.
  sleep(Math.random() * 2 + 1);
}
