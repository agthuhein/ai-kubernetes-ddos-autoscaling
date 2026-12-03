"""Offline evaluation of the trained LUCID model on recordings it has never seen.

1. Checks that the numpy detector (sidecar/lucid/lucid_model.py) gives the same
   scores as TensorFlow (the original Keras model).
2. Per SAMPLE (one connection in one 10 s window), threshold 0.5 as in LUCID:
   accuracy, precision, TPR (attack caught), FPR (legit wrongly flagged), F1.
3. Per CLIENT IP and window, as the proxy will block (majority rule: an IP is
   flagged when more than half of its connections in that window are flagged):
   legit IPs wrongly flagged, attack IPs caught, first detection after the attack start.

usage: python evaluate.py <model.h5> <weights.npz> <dataset dir> <recordings dir> <name>... [--out report.md]
       name = test-a, test-b, ...  (files <tw>t-<n>n-<name>-test.hdf5 / -keys.npz in <dataset dir>)
"""
import argparse, glob, os, sys
import numpy as np
import h5py
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'sidecar', 'lucid'))
from lucid_model import LucidModel

ap = argparse.ArgumentParser()
ap.add_argument('model'); ap.add_argument('weights'); ap.add_argument('ds'); ap.add_argument('recs')
ap.add_argument('names', nargs='+'); ap.add_argument('--out', default=None)
ap.add_argument('--threshold', type=float, default=0.5)
a = ap.parse_args()
out = []
def say(s=''):
    print(s); out.append(s)

np_model = LucidModel(a.weights)
tf_model = None
try:
    from tensorflow.keras.models import load_model
    tf_model = load_model(a.model)
except Exception as e:                               # numpy-only run
    say(f"(TensorFlow not available: {e}; skipping the TF comparison)")


def labels_env(name):
    for d in sorted(glob.glob(os.path.join(a.recs, name + '-*'))):
        env = {}
        for line in open(os.path.join(d, 'labels.env')):
            if '=' in line and not line.startswith('#'):
                k, v = line.strip().split('=', 1); env[k] = v
        return env
    return {}


def rates(y, p):
    tp = int(((p == 1) & (y == 1)).sum()); tn = int(((p == 0) & (y == 0)).sum())
    fp = int(((p == 1) & (y == 0)).sum()); fn = int(((p == 0) & (y == 1)).sum())
    tpr = tp / max(1, tp + fn); fpr = fp / max(1, fp + tn); prec = tp / max(1, tp + fp)
    f1 = 2 * prec * tpr / max(1e-12, prec + tpr); acc = (tp + tn) / max(1, len(y))
    return dict(tp=tp, tn=tn, fp=fp, fn=fn, acc=acc, prec=prec, tpr=tpr, fpr=fpr, f1=f1)


say(f"# LUCID offline evaluation  (threshold {a.threshold})")
for name in a.names:
    f = glob.glob(os.path.join(a.ds, f"*-{name}-test.hdf5"))[0]
    with h5py.File(f, 'r') as h:
        X = np.array(h['set_x']); y = np.array(h['set_y']).astype(int)
    k = np.load(f.replace('-test.hdf5', '-keys.npz'))
    env = labels_env(name); gw = env.get('GATEWAY_IP')

    score = np_model.predict(X)
    say(f"\n## {name}  ({len(y)} samples, {y.mean():.1%} attack)")
    if tf_model is not None:
        tf_score = tf_model.predict(X[..., None], batch_size=2048).ravel()
        same = int(((tf_score > a.threshold) == (score > a.threshold)).sum())
        say(f"numpy vs TensorFlow: max score difference {np.abs(tf_score - score).max():.2e}, "
            f"same decision for {same}/{len(y)} samples")
    pred = (score > a.threshold).astype(int)
    r = rates(y, pred)
    say("Per sample (connection x 10 s window):")
    say(f"  accuracy {r['acc']:.4f}  precision {r['prec']:.4f}  TPR (attack caught) {r['tpr']:.4f}  "
        f"FPR (legit flagged) {r['fpr']:.4f}  F1 {r['f1']:.4f}")
    say(f"  TP {r['tp']}  FN {r['fn']}  FP {r['fp']}  TN {r['tn']}")

    # per client IP and window (majority of its connections flagged -> IP flagged)
    client = np.where(k['src'] == gw, k['dst'], k['src'])
    win = k['window']
    groups = {}
    for c, w, yy, pp in zip(client, win, y, pred):
        g = groups.setdefault((c, w), [yy, 0, 0]); g[1] += 1; g[2] += pp
    ip_y = np.array([g[0] for g in groups.values()])
    ip_p = np.array([int(g[2] * 2 > g[1]) for g in groups.values()])
    ri = rates(ip_y, ip_p)
    say("Per client IP x window (majority rule, as the proxy would block):")
    say(f"  attack IP-windows caught {ri['tp']}/{ri['tp'] + ri['fn']} ({ri['tpr']:.1%})   "
        f"legit IP-windows wrongly flagged {ri['fp']}/{ri['fp'] + ri['tn']} ({ri['fpr']:.1%})")
    ta = float(env.get('T_ATTACK_START', 'nan'))
    first = {}
    for (c, w), g in groups.items():
        if g[0] == 1 and g[2] * 2 > g[1]:
            first[c] = min(first.get(c, 1e18), w)
    att_ips = {c for (c, w), g in groups.items() if g[0] == 1}
    if att_ips:
        caught = [first[c] - ta for c in att_ips if c in first]
        say(f"  attacker IPs ever flagged: {len(caught)}/{len(att_ips)}"
            + (f";  first flag after attack start: median {np.median(caught):.0f} s "
               f"(window start; + up to 10 s until the window closes)" if caught else ""))
    legit_ips = {c for (c, w), g in groups.items() if g[0] == 0}
    bad = {c for (c, w), g in groups.items() if g[0] == 0 and g[2] * 2 > g[1]}
    say(f"  legit IPs ever flagged: {len(bad)}/{len(legit_ips)}")

if a.out:
    open(a.out, 'w').write('\n'.join(out) + '\n')
