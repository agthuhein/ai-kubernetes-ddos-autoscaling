"""Quick check of the LUCID training container on this machine (before the long training).

1. Libraries load (TensorFlow, scikit-learn, h5py) - versions printed.
2. Speed: LUCID's own model (lucid_cnn.Conv2DModel, k=64, h=3, t=10, n=10) trained for
   2 epochs on 200,000 random samples -> seconds per epoch, and a rough estimate for the
   full grid search (32 combinations, early stopping).
No real data is used and nothing is written.

usage (inside lucid-train image): python models/lucid/train_check.py
"""
import os, sys, time
sys.path.insert(0, '/opt/lucid')
import numpy as np
import tensorflow as tf, sklearn, h5py
print(f"TensorFlow {tf.__version__}, scikit-learn {sklearn.__version__}, h5py {h5py.__version__}, "
      f"CPUs visible {os.cpu_count()}")
from lucid_cnn import Conv2DModel

N = 200_000
X = np.random.rand(N, 10, 11, 1).astype(np.float64)
y = np.random.randint(0, 2, N)
m = Conv2DModel('check', X.shape[1:], X.shape[2], kernels=64, learning_rate=0.01)
m.fit(X[:1000], y[:1000], epochs=1, batch_size=1024, verbose=0)          # warm-up
t = time.time()
m.fit(X, y, epochs=2, batch_size=1024, verbose=0)
per_epoch = (time.time() - t) / 2
real_train = 310_000          # ~ training samples expected after LUCID's balancing (2 datasets)
ep = per_epoch * real_train / N
print(f"\n{per_epoch:.1f} s per epoch on {N:,} samples -> ~{ep:.0f} s per epoch on ~{real_train:,} samples")
for epochs in (30, 60):
    print(f"  grid search 32 combinations x ~{epochs} epochs: ~{32 * epochs * ep / 3600:.1f} h")
print("CHECK OK")
