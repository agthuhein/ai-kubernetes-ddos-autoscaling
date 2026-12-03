"""Build LUCID datasets from our recordings (experiments/lucid-data/<name>/).

  --train <rec> ...   recordings to TRAIN on. Features -> LUCID's own preprocessing
                      (lucid_dataset_parser.py --preprocess_file: balance benign/attack,
                      split 90 % train / 10 % validation, normalise) -> *-train/-val/-test.hdf5
  --test <rec> ...    recordings to TEST on (never seen in training). Not balanced:
                      every sample, as it happens. -> test-<name>.hdf5 + test-<name>-keys.npz
                      (flow 5-tuple + window per sample, for per-IP evaluation)

Labels come from labels.env of each recording (attacker IP range -> gateway = attack).
Features come from sidecar/lucid/lucid_features.py (tshark), checked identical to LUCID's parser.

usage: python build_dataset.py --lucid <lucid-src> --out <dir> --train <rec>... --test <rec>... [--tw 10 --n 10]
"""
import argparse, ipaddress, os, pickle, subprocess, sys, time
import numpy as np
import h5py
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'sidecar', 'lucid'))
import lucid_features as LF

ap = argparse.ArgumentParser()
ap.add_argument('--lucid', required=True, help='folder with the original LUCID code')
ap.add_argument('--out', required=True)
ap.add_argument('--train', nargs='*', default=[])
ap.add_argument('--test', nargs='*', default=[])
ap.add_argument('--tw', type=int, default=10, help='time window (s)')
ap.add_argument('--n', type=int, default=10, help='max packets per flow per window')
ap.add_argument('--id', default='SEATSURGE', help='dataset id (part of the file names)')
a = ap.parse_args()
os.makedirs(a.out, exist_ok=True)


def read_labels(rec):
    env = {}
    for line in open(os.path.join(rec, 'labels.env')):
        line = line.strip()
        if line and not line.startswith('#') and '=' in line:
            k, v = line.split('=', 1); env[k] = v
    return env


def flows_of(rec):
    env = read_labels(rec)
    net, gw = ipaddress.ip_network(env['ATTACK_CIDR']), env['GATEWAY_IP']
    def label(k):   # LUCID labels a flow by its (source, destination) IP pair
        return int((k[2] == gw and ipaddress.ip_address(k[0]) in net) or
                   (k[0] == gw and ipaddress.ip_address(k[2]) in net))
    t = time.time()
    flows = LF.extract_pcap(os.path.join(rec, 'capture.pcap.gz'), a.tw, a.n, label)
    n_s = sum(len(f) - 1 for _, f in flows); n_a = sum(len(f) - 1 for _, f in flows if f['label'])
    print(f"  {os.path.basename(rec.rstrip('/'))}: {len(flows)} flows, {n_s} samples "
          f"({n_a} attack, {n_s - n_a} legit)  [{time.time() - t:.0f} s]")
    return flows


if a.train:
    print("TRAIN recordings:")
    flows = []
    for rec in a.train:
        flows += flows_of(rec)
    data = os.path.join(a.out, f"{a.tw}t-{a.n}n-{a.id}-preprocess.data")
    pickle.dump(flows, open(data, 'wb'))
    # LUCID's own step 2: balance + split + normalise (+ history.log)
    subprocess.run([sys.executable, 'lucid_dataset_parser.py', '--preprocess_file', os.path.abspath(data),
                    '--output_folder', os.path.abspath(a.out)], cwd=a.lucid, check=True)

if a.test:
    print("TEST recordings (not balanced):")
    for rec in a.test:
        name = os.path.basename(rec.rstrip('/')).rsplit('-', 2)[0]     # e.g. test-a
        flows = flows_of(rec)
        X, y, keys, wins = [], [], [], []
        for key, f in flows:
            for w, s in f.items():
                if w == 'label':
                    continue
                X.append(LF.normalize(s, a.tw, a.n)); y.append(f['label']); keys.append(key); wins.append(w)
        X = np.array(X); y = np.array(y)
        with h5py.File(os.path.join(a.out, f"{a.tw}t-{a.n}n-{name}-test.hdf5"), 'w') as h:
            h.create_dataset('set_x', data=X); h.create_dataset('set_y', data=y)
        np.savez_compressed(os.path.join(a.out, f"{a.tw}t-{a.n}n-{name}-keys.npz"),
                            src=np.array([k[0] for k in keys]), sport=np.array([k[1] for k in keys]),
                            dst=np.array([k[2] for k in keys]), window=np.array(wins), label=y)
        print(f"    -> {name}: X {X.shape}, attack share {y.mean():.1%}")
