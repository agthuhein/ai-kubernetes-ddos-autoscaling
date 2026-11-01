import { viewProductPage } from './lib/common.js';

// const RATE = parseInt(__ENV.RATE || '800', 10);
// const DURATION = __ENV.DURATION || '5m';
// const PREALLOC = parseInt(__ENV.PREALLOC || '300', 10);
// const MAXVU = parseInt(__ENV.MAXVU || '1500', 10);

// export const options = {
//   discardResponseBodies: true,
//   scenarios: {
//     http_flood: {
//       executor: 'constant-arrival-rate',
//       rate: RATE,
//       timeUnit: '1s',
//       duration: DURATION,
//       preAllocatedVUs: PREALLOC,
//       maxVUs: MAXVU,
//       tags: { traffic: 'attack', profile: 'http-flood' },
//     },
//   },
// };

const RATE = parseInt(__ENV.RATE || '800', 10);
const DURATION = __ENV.DURATION || '5m';
const RAMP = parseInt(__ENV.RAMP || '90', 10);
const PREALLOC = parseInt(__ENV.PREALLOC || '300', 10);
const MAXVU = parseInt(__ENV.MAXVU || '1500', 10);

const stages =
  RAMP > 0
    ? [
        { target: RATE, duration: `${RAMP}s` },
        { target: RATE, duration: DURATION },
      ]
    : [{ target: RATE, duration: DURATION }];

export const options = {
  summaryTrendStats: ['avg', 'min', 'med', 'p(90)', 'p(95)', 'p(99)', 'max'],
  noVUConnectionReuse: true,
  discardResponseBodies: true,
  scenarios: {
    http_flood: {
      executor: 'ramping-arrival-rate',
      startRate: 50,
      timeUnit: '1s',
      preAllocatedVUs: PREALLOC,
      maxVUs: MAXVU,
      stages: stages,
      tags: { traffic: 'attack', profile: 'http-flood' },
    },
  },
};

export default function () {
  viewProductPage();
}
