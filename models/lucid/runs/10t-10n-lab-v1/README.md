# LUCID model 10t-10n-lab-v1 (early test, not used in the experiments: trained on our own lab traffic only)

- Code: original LUCID (doriguzzi/lucid-ddos @ 960ef78), training environment models/lucid/Dockerfile
- Features: sidecar/lucid/lucid_features.py (tshark 4.2.2), checked identical to LUCID's parser
  (models/lucid/check_features.py: all 11 features of every packet equal)
- Settings: time window 10 s, first 10 packets per flow and window
- Training data (LUCID's own balancing + 90/10 split):
  experiments/lucid-data/train-20261115-172414 (1 attacker IP, not blocked)
  experiments/lucid-data/train-blocked-20261115-173932 (1 attacker IP, blocked with 403)
- Test data (never seen in training, not balanced):
  test-a-20261115-174946 (same attack shape), test-b-20261115-175922 (32 attacker IPs, new shape)
- Best hyper-parameters (LUCID grid search, 32 combinations): see training-result.txt
- Exported weights for the live detector: sidecar/lucid/model/weights.npz
  (numpy forward pass = TensorFlow: max score difference < 3e-6, same decision for all 70,680 test samples)
- Offline results: evaluation.md
- Live detector replay check (lucid_live.py on test-a/test-b recordings): every per-IP, per-window
  decision identical to the offline evaluation (276/276 and 1237/1237).
