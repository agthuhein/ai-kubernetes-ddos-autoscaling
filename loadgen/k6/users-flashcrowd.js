import { sleep } from 'k6';
import { viewProductPage } from './lib/common.js';

const BASE_RATE = parseInt(__ENV.BASE_RATE || '30', 10);
const PEAK_RATE = parseInt(__ENV.PEAK_RATE || '300', 10);
const PREALLOC = parseInt(__ENV.PREALLOC || '100', 10);
const MAXVU = parseInt(__ENV.MAXVU || '800', 10);

export const options = {
  scenarios: {
    flash_crowd: {
      executor: 'ramping-arrival-rate',
      startRate: BASE_RATE,
      timeUnit: '1s',
      preAllocatedVUs: PREALLOC,
      maxVUs: MAXVU,
      stages: [
        { target: BASE_RATE, duration: '1m' }, // calm baseline
        { target: PEAK_RATE, duration: '30s' }, // sudden surge
        { target: PEAK_RATE, duration: '3m' }, // sustained peak
        { target: BASE_RATE, duration: '1m' }, // ease back
        { target: BASE_RATE, duration: '1m' }, // settle
      ],
      tags: { traffic: 'legit', profile: 'flashcrowd' },
    },
  },
};

export default function () {
  viewProductPage();
  sleep(Math.random() * 1.5 + 0.5);
}
