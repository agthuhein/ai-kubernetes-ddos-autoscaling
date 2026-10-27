// Calibration: find out how much traffic one productpage pod can serve before
// it saturates. Run this ONCE, against a fixed single replica (HPA disabled),
// to choose sensible RATE values for the other scripts and the HPA target.
//
// It slowly ramps the request rate and records latency/error rate at each step.
// Watch `kubectl top pod` and the k6 summary: the knee where p95 latency climbs
// and CPU approaches the pod's limit is roughly one pod's capacity.
//
//   START_RATE  req/s to begin   (default 10)
//   STEP        req/s per stage  (default 20)
//   STEPS       number of stages (default 10)
//   STEP_TIME   time per stage   (default 45s)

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
