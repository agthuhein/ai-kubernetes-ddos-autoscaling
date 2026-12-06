"""LUCID live detector (Exp 4-6) - runs as a sidecar in the gateway pod.

  packets (tshark, live) -> LUCID features per flow and 10 s window (lucid_features.py)
  -> LUCID CNN (lucid_model.py, numpy) -> score per flow -> per client IP decision
  -> attack-IP list, served on HTTP for the detector proxy (same pod, localhost)

The proxy asks GET /attack-ips every second and blocks (or limits) those IPs.
LUCID never sees the known attacker range; the proxy records the truth only to
measure LUCID's mistakes.

Per client IP, every window:
  IP_RULE=majority  flag the IP if more than half of its flows score > THRESHOLD (default)
  IP_RULE=any       flag the IP if any of its flows does
  CONSECUTIVE=k     the IP must be flagged in k windows in a row (default 1)
  BLOCK_TTL=s       a flagged IP stays on the list for s seconds unless flagged again (default 30)
  RECHECK=true      "block, then check again": an IP that was blocked at any time during a window
                    is NOT judged on that window (its traffic there is mostly our own 403 answers),
                    so the block is not renewed by blocked traffic; after BLOCK_TTL the IP is
                    unblocked and judged again on fresh, real traffic (default false = old behaviour)

Endpoints (LISTEN, default :9100):
  /attack-ips  one IP per line          /metrics  Prometheus counters      /healthz
Every window is also logged as one JSON line (for the experiment analysis).

Capture (CAPTURE):
  ring (default)  dumpcap writes one file per TIME_WINDOW seconds; WORKERS tshark processes turn the
                  finished files into features in parallel (one file = one window). Needed because tshark's
                  dissection is the slow part (~1 CPU core per ~7,000 packets/s) and a flood is bigger.
  stream          one tshark process reading the interface (simple, but falls behind under a flood)
Every window log line has lag_s = how long after the end of the window it was classified.

Env: IFACE=eth0  LISTEN_PORT=8080 (proxy port to watch)  POD_IP (this pod's IP)
     CAPTURE=ring  WORKERS=3  RING_DIR=/tmp/lucid-ring
     WEIGHTS=/app/model/weights.npz  TIME_WINDOW=10  MAX_FLOW_LEN=10  SNAPLEN=192
     THRESHOLD=0.5  IP_RULE=majority  CONSECUTIVE=1  BLOCK_TTL=30
"""
import glob
import json
import os
import select
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lucid_features as LF          # noqa: E402
from lucid_model import LucidModel   # noqa: E402

E = os.environ.get
IFACE = E('IFACE', 'eth0')
PORT = int(E('LISTEN_PORT', '8080'))
POD_IP = E('POD_IP', '')
TW = int(E('TIME_WINDOW', '10'))
N = int(E('MAX_FLOW_LEN', '10'))
SNAPLEN = int(E('SNAPLEN', '192'))
THRESHOLD = float(E('THRESHOLD', '0.5'))
IP_RULE = E('IP_RULE', 'majority')
CONSECUTIVE = int(E('CONSECUTIVE', '1'))
TTL = float(E('BLOCK_TTL', '30'))
RECHECK = E('RECHECK', 'false').lower() in ('1', 'true', 'yes')
LISTEN = E('LISTEN', ':9100')
REPLAY = E('REPLAY', '')        # test mode: read a recording instead of the live interface
CAPTURE = E('CAPTURE', 'ring')  # ring | stream (see above)
WORKERS = int(E('WORKERS', '3'))
RING_DIR = E('RING_DIR', '/tmp/lucid-ring')

model = LucidModel(E('WEIGHTS', '/app/model/weights.npz'))
lock = threading.Lock()
blocked = {}            # ip -> expiry (wall clock)
block_end = {}          # ip -> end of its latest block (RECHECK)
streak = {}             # ip -> windows flagged in a row
stats = dict(packets=0, windows=0, samples_attack=0, samples_benign=0, ips_flagged=0,
             last_window_seconds=0.0, last_samples=0)


def log(obj):
    print(json.dumps(obj, separators=(',', ':')), flush=True)


def relative_time(packets):
    """As in LUCID (apply_labels): time of each packet relative to the first packet of the sample."""
    a = np.array(packets, dtype=np.float64)
    a[:, 0] -= a[:, 0].min()
    return a


def classify_window(flows, w_start):
    """flows: {key: [packet features]} of one window -> update the attack-IP list."""
    t0 = time.time()
    keys = list(flows)
    flagged_ips = []
    if keys:
        X = np.array([LF.normalize(relative_time(flows[k]), TW, N) for k in keys])
        score = model.predict(X)
        per_ip = {}
        for k, s in zip(keys, score):
            ip = k[2] if k[0] == POD_IP else k[0]          # the client end of the flow
            c = per_ip.setdefault(ip, [0, 0])
            c[0] += 1
            c[1] += int(s > THRESHOLD)
        now = time.time()
        skipped = []
        with lock:
            for ip, (total, bad) in per_ip.items():
                if RECHECK and block_end.get(ip, 0.0) > w_start:   # blocked during this window -> do not judge
                    skipped.append(ip)
                    continue
                hit = bad * 2 > total if IP_RULE == 'majority' else bad > 0
                streak[ip] = streak.get(ip, 0) + 1 if hit else 0
                if hit and streak[ip] >= CONSECUTIVE:
                    blocked[ip] = block_end[ip] = now + TTL
                    flagged_ips.append(ip)
            for ip in [i for i, exp in blocked.items() if exp < now]:
                del blocked[ip]
            stats['windows'] += 1
            stats['samples_attack'] += int((score > THRESHOLD).sum())
            stats['samples_benign'] += int((score <= THRESHOLD).sum())
            stats['ips_flagged'] += len(flagged_ips)
            stats['last_samples'] = len(keys)
            stats['last_window_seconds'] = time.time() - t0
            on_list = sorted(blocked)
        log({'window_start': round(w_start, 3), 'samples': len(keys),
             'flagged_samples': int((score > THRESHOLD).sum()),
             'ips': {ip: [t, b] for ip, (t, b) in per_ip.items()},
             'flagged_ips': flagged_ips, 'on_list': on_list, 'not_judged': skipped,
             'process_s': round(time.time() - t0, 4),
             'lag_s': round(time.time() - w_start - TW, 2)})


def capture_loop():
    bpf = f'tcp port {PORT}' + (f' and host {POD_IP}' if POD_IP else '')
    if REPLAY:   # test: same code path on a recording (packet time instead of wall clock)
        cmd = LF.tshark_cmd(REPLAY, live=False, bpf=f'tcp.port == {PORT}')
    else:
        cmd = LF.tshark_cmd(IFACE, live=True, bpf=bpf)
        cmd[1:1] = ['-s', str(SNAPLEN)]                     # same snaplen as the training recordings
    log({'start': ' '.join(cmd), 'threshold': THRESHOLD, 'ip_rule': IP_RULE,
         'consecutive': CONSECUTIVE, 'ttl': TTL, 'recheck': RECHECK})
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1)
    w_start, flows, idx = -1.0, {}, {}                      # current window
    last_pkt_wall = time.time()
    while True:
        r, _, _ = select.select([p.stdout], [], [], 0.5)
        line = p.stdout.readline() if r else None
        if r and not line:
            if REPLAY:
                if flows:
                    classify_window(flows, w_start)
                return
            raise SystemExit('tshark stopped')
        now_ts = None
        parsed = LF.parse_line(line) if line else None
        if parsed:
            now_ts = parsed[2][0]
            stats['packets'] += 1
            last_pkt_wall = time.time()
        # close the window when a packet passes its end; the wall clock is used only when traffic
        # has stopped (no packet for TW s) - NOT while tshark is behind, which would cut tiny windows
        idle = not REPLAY and time.time() - last_pkt_wall > TW
        edge = now_ts if now_ts is not None else (time.time() if idle else -1.0)
        if w_start >= 0 and edge > w_start + TW:
            classify_window(flows, w_start)
            w_start, flows, idx = -1.0, {}, {}
        if not parsed:
            continue
        if w_start < 0:
            w_start = now_ts
        idf, idb, feats = parsed
        key = idx.get(idf) or idx.get(idb)                  # same flow, either direction
        if key is None:
            key = idx[idf] = idx[idb] = idf
            flows[key] = []
        if len(flows[key]) < N:                             # LUCID keeps the first N packets
            flows[key].append(feats)


def flows_of_file(path):
    """One finished ring file (= one time window) -> ({flow: first N packet features}, first packet time)."""
    flows, idx, first = {}, {}, None
    p = subprocess.Popen(LF.tshark_cmd(path), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                         text=True, bufsize=1 << 20)
    n = 0
    for line in p.stdout:
        parsed = LF.parse_line(line)
        if not parsed:
            continue
        n += 1
        idf, idb, feats = parsed
        if first is None:
            first = feats[0]
        key = idx.get(idf) or idx.get(idb)                  # same flow, either direction
        if key is None:
            key = idx[idf] = idx[idb] = idf
            flows[key] = []
        if len(flows[key]) < N:                             # LUCID keeps the first N packets
            flows[key].append(feats)
    p.wait()
    try:
        os.remove(path)
    except OSError:
        pass
    return flows, first, n


def ring_loop():
    """dumpcap -> one file per window -> WORKERS tshark processes in parallel -> classify in time order."""
    os.makedirs(RING_DIR, exist_ok=True)
    for f in glob.glob(os.path.join(RING_DIR, '*')):
        os.remove(f)
    bpf = f'tcp port {PORT}' + (f' and host {POD_IP}' if POD_IP else '')
    cmd = ['dumpcap', '-q', '-n', '-i', IFACE, '-f', bpf, '-s', str(SNAPLEN), '-B', '64',
           '-b', f'duration:{TW}', '-b', 'files:60', '-w', os.path.join(RING_DIR, 'win.pcap')]
    log({'start': ' '.join(cmd), 'capture': 'ring', 'workers': WORKERS, 'threshold': THRESHOLD,
         'ip_rule': IP_RULE, 'consecutive': CONSECUTIVE, 'ttl': TTL, 'recheck': RECHECK})
    dc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    pool = ThreadPoolExecutor(WORKERS)
    pending, submitted = [], set()                          # in time order
    while True:
        if dc.poll() is not None:
            raise SystemExit('dumpcap stopped: ' + dc.stderr.read().decode(errors='replace')[-500:])
        files = sorted(glob.glob(os.path.join(RING_DIR, 'win_*')))
        for f in files[:-1]:                                # the newest file is still being written
            if f not in submitted:
                submitted.add(f)
                pending.append((f, pool.submit(flows_of_file, f)))
        while pending and pending[0][1].done():
            f, fut = pending.pop(0)
            submitted.discard(f)
            flows, first, n = fut.result()
            stats['packets'] += n
            if flows:
                classify_window(flows, first)
        time.sleep(0.2)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def _send(self, body, ctype='text/plain'):
        b = body.encode()
        self.send_response(200)
        self.send_header('Content-Type', ctype)
        self.send_header('Content-Length', str(len(b)))
        self.end_headers()
        try:
            self.wfile.write(b)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def do_GET(self):
        if self.path.startswith('/attack-ips'):
            now = time.time()
            with lock:
                ips = [ip for ip, exp in blocked.items() if exp >= now]
            self._send(''.join(ip + '\n' for ip in ips))
        elif self.path.startswith('/metrics'):
            with lock:
                s = dict(stats); n = len(blocked)
            self._send(
                '# TYPE lucid_packets_total counter\nlucid_packets_total %d\n'
                '# TYPE lucid_windows_total counter\nlucid_windows_total %d\n'
                '# TYPE lucid_samples_total counter\n'
                'lucid_samples_total{verdict="attack"} %d\nlucid_samples_total{verdict="benign"} %d\n'
                '# TYPE lucid_ips_flagged_total counter\nlucid_ips_flagged_total %d\n'
                '# TYPE lucid_attack_ips gauge\nlucid_attack_ips %d\n'
                '# TYPE lucid_window_process_seconds gauge\nlucid_window_process_seconds %.4f\n'
                % (s['packets'], s['windows'], s['samples_attack'], s['samples_benign'],
                   s['ips_flagged'], n, s['last_window_seconds']), 'text/plain; version=0.0.4')
        elif self.path.startswith('/healthz'):
            self._send('ok\n')
        else:
            self.send_error(404)


if __name__ == '__main__':
    host, port = LISTEN.rsplit(':', 1)
    srv = ThreadingHTTPServer((host or '0.0.0.0', int(port)), Handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    if CAPTURE == 'ring' and not REPLAY:
        ring_loop()
    else:
        capture_loop()
