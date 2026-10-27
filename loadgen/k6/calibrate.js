import { sleep } from 'k6';
import { viewProductPage } from './lib/common.js';

const START = parseInt(__ENV.START_RATE || '10', 10);
const STEP = parseInt(__ENV.STEP || '20', 10);
const STEPS = parseInt(__ENV.STEPS || '10', 10);
const STEP_TIME = __ENV.STEP_TIME || '45s';

const stages = [];
for (let i = 1; i <= STEPS; i++) {
  stages.push({ target: START + STEP * i, duration: STEP_TIME });
}

export const options = {
  scenarios: {
    ramp: {
      executor: 'ramping-arrival-rate',
      startRate: START,
      timeUnit: '1s',
      preAllocatedVUs: 100,
      maxVUs: 2000,
      stages,
      tags: { traffic: 'legit', profile: 'calibrate' },
    },
  },
};

export default function () {
  viewProductPage();
  sleep(0.5);
}
