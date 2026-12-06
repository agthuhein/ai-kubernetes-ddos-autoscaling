"""LUCID bias audit (offline): which of the 11 features reveal the ENVIRONMENT,
which carry the LABEL, and which features the trained models RELY on.

1. Environment fingerprint: per feature, a classifier sees only that feature
   (its 10 packet values) and must tell public data (CIC-IDS2017/2018) from
   SeatSurge lab data. Done separately for benign and for attack samples, so
   it measures the environment, not the class. Balanced accuracy 0.5 = the
   feature does not reveal the environment, 1.0 = it fully does.
2. Label signal inside the lab: per feature, a classifier trained on the lab
   train (one feature only) must tell attack from legit; tested on the lab
   recordings test-a..d that were never used for training.
3. Model reliance: permutation importance. One feature is shuffled across
   samples (breaks its link to the label, keeps its distribution); the drop in
   F1 / change in FPR shows how much the model uses it.

Usage (make lucid-bias-audit):
  python3 models/lucid/bias_audit.py --root data/lucid --lab IDSLAB --out <out.md> \
      --model public=<weights.npz> --model adapted=<weights.npz> [--model clean=<weights.npz>]
  --lab: the lab dataset in data/lucid/prep/ whose train/test split is audited (IDSLAB or IDSCLEAN)
"""
import argparse
import os
import sys
import h5py
import numpy as np
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.metrics import balanced_accuracy_score
from sklearn.model_selection import cross_val_score

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'sidecar', 'lucid'))
from lucid_model import LucidModel  # noqa: E402

F = ['timestamp', 'packet_length', 'highest_layer', 'IP_flags', 'protocols', 'TCP_length',
     'TCP_ack', 'TCP_flags', 'TCP_window_size', 'UDP_length', 'ICMP_type']
ap = argparse.ArgumentParser()
ap.add_argument('--root', default='data/lucid')
ap.add_argument('--lab', default='IDSLAB')
ap.add_argument('--out', required=True)
ap.add_argument('--model', action='append', required=True, help='name=weights.npz')
a = ap.parse_args()
root, out, LAB = a.root, a.out, a.lab
MODELS = [m.split('=', 1) for m in a.model]
rng = np.random.default_rng(42)


def load(p):
    with h5py.File(p) as f:
        X = f['set_x'][:].astype(np.float32)
        y = f['set_y'][:].astype(int)
    return (X[..., 0] if X.ndim == 4 else X), y


def sub(X, y, n):
    if len(y) <= n:
        return X, y
    i = rng.choice(len(y), n, replace=False)
    return X[i], y[i]


P = root + '/prep/'
D = {
    'IDS2017': load(P + 'IDS2017/10t-10n-IDS2017-dataset-test.hdf5'),
    'IDS2018': load(P + 'IDS2018/10t-10n-IDS2018-dataset-test.hdf5'),
    'LAB-train': load(P + f'{LAB}/10t-10n-{LAB}-dataset-train.hdf5'),
    'LAB-test': load(P + f'{LAB}/10t-10n-{LAB}-dataset-test.hdf5'),
}
for k in 'abcd':
    D['test-' + k] = load(f'{root}/lab-full/10t-10n-test-{k}-test.hdf5')

lines = ['# LUCID bias audit', '', f'Lab dataset: {LAB}. Models: ' + ', '.join(f'{n} ({w})' for n, w in MODELS), '']

# ---------------------------------------------------------------- 1. environment
pub = [sub(*D['IDS2017'], 10000), sub(*D['IDS2018'], 10000)]
lab = [sub(*D['LAB-test'], 6000)] + [sub(*D['test-' + k], 3500) for k in 'abcd']
Xp = np.concatenate([x for x, _ in pub]); yp = np.concatenate([y for _, y in pub])
Xl = np.concatenate([x for x, _ in lab]); yl = np.concatenate([y for _, y in lab])
env = {}
lines += ['## 1. Does the feature reveal the environment? (public vs SeatSurge lab)',
          'Balanced accuracy of a classifier that sees ONLY this feature (5-fold CV). 0.50 = no, 1.00 = fully.', '',
          '| Feature | benign samples | attack samples |', '|---|---|---|']
for i, fn in enumerate(F):
    row = []
    for cls in (0, 1):
        a = Xp[yp == cls][:, :, i]; b = Xl[yl == cls][:, :, i]
        n = min(len(a), len(b)); a = a[rng.choice(len(a), n, replace=False)]; b = b[rng.choice(len(b), n, replace=False)]
        X = np.concatenate([a, b]); t = np.r_[np.zeros(n), np.ones(n)]
        s = cross_val_score(HistGradientBoostingClassifier(max_iter=100), X, t, cv=5, scoring='balanced_accuracy').mean()
        row.append(s)
    env[fn] = row
    lines.append(f'| {fn} | {row[0]:.2f} | {row[1]:.2f} |')

# ---------------------------------------------------------------- 2. label signal in the lab
Xtr, ytr = sub(*D['LAB-train'], 30000)
lines += ['', f'## 2. Label signal inside the lab: one-feature classifier, trained on {LAB} train',
          f'Balanced accuracy on {LAB} test and on the recordings never used for training (0.50 = no signal).', '',
          f'| Feature | {LAB} test | test-a | test-b | test-c | test-d |', '|---|---|---|---|---|---|']
for i, fn in enumerate(F):
    clf = HistGradientBoostingClassifier(max_iter=100).fit(Xtr[:, :, i], ytr)
    r = []
    for k in ['LAB-test', 'test-a', 'test-b', 'test-c', 'test-d']:
        X, y = sub(*D[k], 30000)
        r.append(balanced_accuracy_score(y, clf.predict(X[:, :, i])))
    lines.append(f'| {fn} | ' + ' | '.join(f'{v:.2f}' for v in r) + ' |')


# ---------------------------------------------------------------- 3. model reliance
def scores(m, X, y):
    p = m.predict(X) >= 0.5
    tp = (p & (y == 1)).sum(); fp = (p & (y == 0)).sum(); fn_ = (~p & (y == 1)).sum()
    tpr = tp / max(1, (y == 1).sum()); fpr = fp / max(1, (y == 0).sum())
    f1 = 2 * tp / max(1, 2 * tp + fp + fn_)
    return tpr, fpr, f1


ALL = ['IDS2017', 'IDS2018', 'LAB-test', 'test-a', 'test-b', 'test-c', 'test-d']
for name, w in MODELS:
    sets = ALL
    m = LucidModel(w)
    lines += ['', f'## 3. Model reliance: {name}',
              'Permutation importance: F1 drop when ONE feature is shuffled across samples (mean of 3 shuffles). '
              'Baseline row = unchanged data (TPR / FPR / F1).', '',
              '| Feature | ' + ' | '.join(k.replace('LAB', LAB) for k in sets) + ' |', '|---|' + '---|' * len(sets)]
    data = {k: sub(*D[k], 20000) for k in sets}
    base = {k: scores(m, *data[k]) for k in sets}
    lines.append('| *baseline TPR/FPR/F1* | ' + ' | '.join(f'{b[0]:.2f}/{b[1]:.2f}/{b[2]:.2f}' for b in base.values()) + ' |')
    for i, fn in enumerate(F):
        cells = []
        for k in sets:
            X, y = data[k]; drops = []; dfpr = []
            for _ in range(3):
                Xs = X.copy(); Xs[:, :, i] = Xs[rng.permutation(len(Xs)), :, i]
                t = scores(m, Xs, y); drops.append(base[k][2] - t[2]); dfpr.append(t[1] - base[k][1])
            d = np.mean(drops); f = np.mean(dfpr)
            cells.append(f'{d:+.2f}' + (f' (FPR {f:+.2f})' if abs(f) >= 0.05 else ''))
        lines.append(f'| {fn} | ' + ' | '.join(cells) + ' |')

open(out, 'w').write('\n'.join(lines) + '\n')
print('\n'.join(lines))
