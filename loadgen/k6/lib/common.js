// Shared helpers for every k6 script in the thesis.
// All traffic targets the Bookinfo productpage inside the cluster.
// The only difference between "legitimate" and "attack" load is the request
// rate and which node (IP range) it comes from -- both are plain HTTP GETs.

import http from 'k6/http';
import { check } from 'k6';

// Target is set per run (see run-k6.sh); defaults to the in-cluster Service.
export const BASE_URL =
  __ENV.TARGET_URL || 'http://productpage.bookinfo.svc.cluster.local:9080';

// A real user viewing the page also pulls its sub-resources; productpage does
// that server-side, so one GET /productpage reflects one page view.
export function viewProductPage() {
  const res = http.get(`${BASE_URL}/productpage`, {
    tags: { endpoint: 'productpage' },
  });
  check(res, { 'status is 200': (r) => r.status === 200 });
  return res;
}

// Health endpoint: cheaper, used by the calibration script.
export function hitHealth() {
  return http.get(`${BASE_URL}/health`, { tags: { endpoint: 'health' } });
}
