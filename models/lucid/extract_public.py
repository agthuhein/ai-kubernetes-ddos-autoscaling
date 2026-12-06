"""Extract LUCID samples from the PUBLIC datasets used in the LUCID paper (public model, Exp 4).

Output = the same .data file LUCID's own parser writes in its first step
(lucid_dataset_parser.py --dataset_type ... --dataset_folder ...): a pickled list of
(5-tuple, {window_start: packets x 11 array, 'label': 0/1}).
LUCID's own second step (--preprocess_file / --balance_folder) then balances,
splits and normalises it - unchanged.

Features: sidecar/lucid/lucid_features.py (tshark), verified identical to LUCID's
pyshark parser; run inside the lucid-sidecar image so training and live detection
use the same tshark version.
Labels: exactly LUCID's own attacker/victim lists (lucid_dataset_parser.py @ 960ef78,
DOS2017 / DOS2018): a flow is DDoS if it goes between an attacker and a victim IP.

usage: python3 extract_public.py <IDS2017|IDS2018> <out.data> <pcap> [<pcap> ...] [--tw 10 --n 10]
"""
import argparse, os, pickle, subprocess, sys, time
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'sidecar', 'lucid'))
import lucid_features as LF

# copied from LUCID (lucid_dataset_parser.py @ 960ef78)
SPECS = {
    'IDS2017': {'attackers': ['172.16.0.1'], 'victims': ['192.168.10.50']},
    'IDS2018': {'attackers': ['18.218.115.60', '18.219.9.1', '18.219.32.43', '18.218.55.126', '52.14.136.135',
                              '18.219.5.43', '18.216.200.189', '18.218.229.235', '18.218.11.51', '18.216.24.42'],
                'victims': ['18.218.83.150', '172.31.69.28']},
}

ap = argparse.ArgumentParser()
ap.add_argument('dataset', choices=SPECS)
ap.add_argument('out')
ap.add_argument('pcaps', nargs='+')
ap.add_argument('--tw', type=int, default=10)
ap.add_argument('--n', type=int, default=10)
a = ap.parse_args()
A, V = set(SPECS[a.dataset]['attackers']), set(SPECS[a.dataset]['victims'])


def label(k):   # LUCID's parse_labels: (attacker, victim) pairs, both directions
    return int((k[0] in A and k[2] in V) or (k[0] in V and k[2] in A))


class CompactFlowWindows(LF.FlowWindows):
    """Same logic as LUCID's store_packet (LF.FlowWindows); finished windows are
    stored as float64 arrays instead of Python lists, so a whole day fits in memory."""

    def __init__(self, tw, n):
        super().__init__(tw, n)
        self.touched = []          # (flow, window) pairs of the current window

    def add(self, parsed):
        if parsed is None:
            return
        w_before = self.window_start
        super().add(parsed)
        if self.window_start != w_before and w_before != -1:
            self._compact(w_before)
        idf, idb, _ = parsed
        k = idf if idf in self.flows else idb
        self.touched.append(k)

    def _compact(self, w):
        for k in set(self.touched):
            p = self.flows[k].get(w)
            if isinstance(p, list):
                self.flows[k][w] = np.array(p, dtype=np.float64)
        self.touched = []


all_flows = []
for pcap in a.pcaps:          # like LUCID: every pcap file is parsed on its own
    t0 = time.time(); n = 0
    fw = CompactFlowWindows(a.tw, a.n)
    p = subprocess.Popen(LF.tshark_cmd(pcap), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                         text=True, bufsize=1 << 20)
    for line in p.stdout:
        fw.add(LF.parse_line(line))
        n += 1
        if n % 2_000_000 == 0:
            el = time.time() - t0
            print(f"  {os.path.basename(pcap)}: {n/1e6:.0f} M packets, {len(fw.flows)} flows, "
                  f"{n/el:,.0f} packets/s", flush=True)
    p.wait()
    flows = fw.labelled(label)
    s = sum(len(f) - 1 for _, f in flows); d = sum(len(f) - 1 for _, f in flows if f['label'])
    print(f"{os.path.basename(pcap)}: {n} packets, {len(flows)} flows, {s} samples "
          f"({d} DDoS, {s - d} benign) in {time.time()-t0:.0f} s", flush=True)
    all_flows += flows

os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
with open(a.out, 'wb') as f:
    pickle.dump(all_flows, f)
s = sum(len(f) - 1 for _, f in all_flows); d = sum(len(f) - 1 for _, f in all_flows if f['label'])
print(f"DONE {a.dataset}: {len(all_flows)} flows, {s} samples ({d} DDoS, {s-d} benign) -> {a.out} "
      f"({os.path.getsize(a.out)/1e6:.0f} MB)")
