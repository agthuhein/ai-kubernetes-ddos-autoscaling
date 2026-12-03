"""LUCID CNN forward pass in numpy (inference only, no TensorFlow).

Same layers as LUCID's Conv2DModel (lucid_cnn.py):
  Conv2D(k kernels, size h x 11, stride 1, 'valid') -> ReLU -> GlobalMaxPooling -> Dense(1, sigmoid)
(Dropout only acts during training, so it is not needed here.)
Weights come from the trained Keras model, exported by models/lucid/export_weights.py
into an .npz file: conv_w (h, 11, 1, k), conv_b (k,), fc_w (k, 1), fc_b (1,).
models/lucid/evaluate.py checks that the scores equal TensorFlow's.
"""
import numpy as np


class LucidModel:
    def __init__(self, npz_path):
        w = np.load(npz_path)
        self.conv_w = w['conv_w'][:, :, 0, :].astype(np.float64)   # (h, 11, k)
        self.conv_b = w['conv_b'].astype(np.float64)               # (k,)
        self.fc_w = w['fc_w'][:, 0].astype(np.float64)             # (k,)
        self.fc_b = float(w['fc_b'][0])
        self.h = self.conv_w.shape[0]

    def predict(self, X):
        """X: (samples, n packets, 11) normalised -> attack probability per sample (0..1)."""
        X = np.asarray(X, dtype=np.float64)
        if X.ndim == 4:                        # (samples, n, 11, 1) as stored by LUCID
            X = X[..., 0]
        rows = X.shape[1] - self.h + 1
        # convolution: every window of h consecutive packets x all 11 features
        conv = np.stack([np.einsum('sjf,jfk->sk', X[:, r:r + self.h, :], self.conv_w) for r in range(rows)], axis=1)
        conv = np.maximum(conv + self.conv_b, 0.0)          # ReLU
        pooled = conv.max(axis=1)                           # global max pooling over the packet axis
        z = pooled @ self.fc_w + self.fc_b
        return 1.0 / (1.0 + np.exp(-np.clip(z, -60.0, 60.0)))   # sigmoid (clipped: no overflow)
