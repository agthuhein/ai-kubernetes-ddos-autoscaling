import { viewProductPage } from './lib/common.js';

const RATE = parseInt(__ENV.RATE || '800', 10);
const DURATION = __ENV.DURATION || '5m';
const PREALLOC = parseInt(__ENV.PREALLOC || '300', 10);
const MAXVU = parseInt(__ENV.MAXVU || '1500', 10);

export const options = {
  discardResponseBodies: true,
  scenarios: {
    http_flood: {
      executor: 'constant-arrival-rate',
      rate: RATE,
      timeUnit: '1s',
      duration: DURATION,
      preAllocatedVUs: PREALLOC,
      maxVUs: MAXVU,
      tags: { traffic: 'attack', profile: 'http-flood' },
    },
  },
};

export default function () {
  viewProductPage();
}
