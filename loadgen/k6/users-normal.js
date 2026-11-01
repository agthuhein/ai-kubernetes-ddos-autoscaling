import { sleep } from 'k6';
import { viewProductPage } from './lib/common.js';

const RATE = parseInt(__ENV.RATE || '30', 10);
const DURATION = __ENV.DURATION || '5m';
const PREALLOC = parseInt(__ENV.PREALLOC || '50', 10);
const MAXVU = parseInt(__ENV.MAXVU || '200', 10);

export const options = {
  summaryTrendStats: ['avg', 'min', 'med', 'p(90)', 'p(95)', 'p(99)', 'max'],
  noVUConnectionReuse: true,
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

  thresholds: {
    'http_req_failed{endpoint:productpage}': ['rate<0.01'],
    'http_req_duration{endpoint:productpage}': ['p(95)<800'],
  },
};

export default function () {
  viewProductPage();

  sleep(Math.random() * 2 + 1);
}
