// Attack profile for the experiment: a high-rate stream of GET /productpage
// with no think time. In this lab it plays the role of an L7 HTTP flood -- the
// kind of load that drives a naive HPA to scale up on traffic that brings no
// real users. Mechanically it is the same plain HTTP GET as the user scripts,
// just at a much higher constant rate and sent from the attack-load node's IP
// range so the detector can be scored against ground truth.
//
// LAB USE ONLY: run this only against the Bookinfo app in this local cluster.
//
//   RATE      requests per second            (default 800)
//   DURATION  how long to sustain it         (default 5m)
//   PREALLOC  pre-allocated VUs              (default 300)
//   MAXVU     max VUs                        (default 1500)

import { viewProductPage } from './lib/common.js';

const RATE = parseInt(__ENV.RATE || '800', 10);
const DURATION = __ENV.DURATION || '5m';
const PREALLOC = parseInt(__ENV.PREALLOC || '300', 10);
const MAXVU = parseInt(__ENV.MAXVU || '1500', 10);

export const options = {
  // No thresholds: during an attack we EXPECT errors and high latency.
  // Those are measured as outcomes, not treated as test failures.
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
  // No sleep(): back-to-back requests are what makes this a flood rather than
  // a browsing session.
  viewProductPage();
}
