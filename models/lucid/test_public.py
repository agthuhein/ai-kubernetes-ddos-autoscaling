"""Test the public LUCID model on the held-out TEST splits (never used in training),
like Table VI of the LUCID paper, and check the exported numpy weights.

For every *test.hdf5 in the given folders (UNB201X = mix, IDS2017, IDS2018):
  - TensorFlow (original Keras model) vs numpy detector (sidecar/lucid/lucid_model.py,
    used live in the gateway): max score difference + same decisions
  - ACC, FPR, PPV (precision), TPR (recall), F1 at threshold 0.5 (paper's metrics)

usage: python test_public.py <model.h5> <weights.npz> <folder>... [--out report.md]
"""
import argparse, glob, os, sys
import numpy as np
import h5py
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'sidecar', 'lucid'))
from lucid_model import LucidModel
from tensorflow.keras.models import load_model

ap = argparse.ArgumentParser()
ap.add_argument('model'); ap.add_argument('weights'); ap.add_argument('folders', nargs='+')
ap.add_argument('--out'); ap.add_argument('--threshold', type=float, default=0.5)
a = ap.parse_args()
tf_model, np_model = load_model(a.model), LucidModel(a.weights)
lines = [f"# LUCID public model - test results (threshold {a.threshold})", "",
         f"model: {a.model}", "",
         "| Test set | Samples | DDoS share | ACC | FPR | PPV | TPR | F1 | numpy = TF |",
         "|---|---|---|---|---|---|---|---|---|"]
for folder in a.folders:
    for f in sorted(glob.glob(os.path.join(folder, '*test.hdf5'))):
        with h5py.File(f, 'r') as h:
            X = np.array(h['set_x']); y = np.array(h['set_y']).astype(int).ravel()
        s_tf = tf_model.predict(X, batch_size=2048).ravel()
        s_np = np_model.predict(X)
        p = (s_tf > a.threshold).astype(int)
        same = int(((s_np > a.threshold).astype(int) == p).sum())
        tp = int(((p == 1) & (y == 1)).sum()); tn = int(((p == 0) & (y == 0)).sum())
        fp = int(((p == 1) & (y == 0)).sum()); fn = int(((p == 0) & (y == 1)).sum())
        acc = (tp + tn) / len(y); fpr = fp / max(1, fp + tn); ppv = tp / max(1, tp + fp)
        tpr = tp / max(1, tp + fn); f1 = 2 * ppv * tpr / max(1e-12, ppv + tpr)
        name = os.path.basename(f).replace('.hdf5', '')
        lines.append(f"| {name} | {len(y):,} | {y.mean():.1%} | {acc:.4f} | {fpr:.4f} | {ppv:.4f} | {tpr:.4f} | "
                     f"{f1:.4f} | {same}/{len(y)} same, max diff {np.abs(s_tf - s_np).max():.1e} |")
        lines.append(f"|  | TP {tp:,} FN {fn:,} FP {fp:,} TN {tn:,} | | | | | | | |")
print('\n'.join(lines))
if a.out:
    open(a.out, 'w').write('\n'.join(lines) + '\n')
