# LUCID model 10t-10n-public-v1 (Exp 5, universal model: public data only)

One model, trained once, used unchanged in the local lab and in the cloud.

- Code: original LUCID (doriguzzi/lucid-ddos @ 960ef78), unchanged; training container models/lucid/Dockerfile
  (Python 3.9, TensorFlow 2.7.1, scikit-learn 1.0.2), run on a MacBook Pro M3 Pro (amd64 via Rosetta, 10 CPUs)
- Settings: time window t = 10 s, n = 10 packets per flow and window, 11 features (paper Table II)
- Features: sidecar/lucid/lucid_features.py (tshark 4.2.2, full packets), identical to LUCID's parser
- Labels: LUCID's own attacker/victim IP lists (DOS2017 / DOS2018)

## Data (make lucid-public-2017 / lucid-public-2018 / lucid-2018-benign-fetch / lucid-public-2018-benign / lucid-public-train)
- CIC-IDS2017 Friday-WorkingHours.pcap, 15:30-17:00 local (18:30-20:00 UTC) as in the paper:
  252,968 samples (156,581 DDoS, 96,387 benign)
- CSE-CIC-IDS2018 Wed 21 Feb, victim capture UCAP172.31.69.28 part 1+2: 1,111,121 samples
  (1,106,608 DDoS, 4,513 benign) + benign traffic of 10 other hosts of the same day, chosen at
  random (seed 42, models/lucid/fetch_2018_benign.py), following the paper ("benign flows randomly
  selected from the same year", Sec. IV-B): 272,950 benign samples
- LUCID preprocessing per dataset (balance 50/50, 81/9/10 split, normalise), then equal-share mix
  (--balance_folder, "UNB201X"): 385,550 samples = 312,280 train / 34,712 val / 38,558 test

## Training (make lucid-train, ~40 min)
- Grid search over 32 combinations (lucid_cnn.py). Best: learning rate 0.01, batch 1024, k = 64 kernels,
  no dropout, no regularisation -> 2,241 parameters (same as the paper)
- Validation F1 0.9973 (accuracy 0.9972, 34,712 samples)

## Test (make lucid-test, held-out test splits, threshold 0.5) - see test-results.md
| Test set | Samples | ACC | FPR | PPV | TPR | F1 | Paper Table VI (t=n=100) F1 |
|---|---|---|---|---|---|---|---|
| CIC2017 | 19,279 | 0.9981 | 0.0038 | 0.9962 | 1.0000 | 0.9981 | 0.9966 |
| CSECIC2018 | 55,495 | 0.9958 | 0.0084 | 0.9918 | 0.9999 | 0.9958 | 0.9987 |
| Mix (UNB201X-style) | 38,558 | 0.9964 | 0.0071 | 0.9930 | 0.9999 | 0.9965 | 0.9946 |

- numpy detector (sidecar/lucid/lucid_model.py) = TensorFlow on all 113,332 test samples
  (same decision for every sample, max score difference 1.8e-06)
- Files: output/10t-10n-IDS201X-LUCID.h5 (Keras), output/10t-10n-IDS201X-LUCID.csv (validation),
  weights.npz (for the live detector), training-log.txt, test-results.md
