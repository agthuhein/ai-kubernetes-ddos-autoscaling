# LUCID bias audit

Lab dataset: IDSCLEAN. Models: adapted (models/lucid/runs/10t-10n-adapted-v1/weights.npz), clean (models/lucid/runs/10t-10n-clean-v1/weights.npz)

## 1. Does the feature reveal the environment? (public vs SeatSurge lab)
Balanced accuracy of a classifier that sees ONLY this feature (5-fold CV). 0.50 = no, 1.00 = fully.

| Feature | benign samples | attack samples |
|---|---|---|
| timestamp | 0.98 | 0.99 |
| packet_length | 1.00 | 1.00 |
| highest_layer | 0.99 | 0.99 |
| IP_flags | 0.87 | 0.59 |
| protocols | 0.98 | 1.00 |
| TCP_length | 0.99 | 0.99 |
| TCP_ack | 0.98 | 1.00 |
| TCP_flags | 0.97 | 0.99 |
| TCP_window_size | 1.00 | 1.00 |
| UDP_length | 0.65 | 0.51 |
| ICMP_type | 0.50 | 0.50 |

## 2. Label signal inside the lab: one-feature classifier, trained on IDSCLEAN train
Balanced accuracy on IDSCLEAN test and on the recordings never used for training (0.50 = no signal).

| Feature | IDSCLEAN test | test-a | test-b | test-c | test-d |
|---|---|---|---|---|---|
| timestamp | 0.88 | 0.82 | 0.84 | 0.97 | 0.68 |
| packet_length | 0.75 | 0.65 | 0.51 | 0.98 | 0.72 |
| highest_layer | 0.74 | 0.65 | 0.50 | 0.98 | 0.68 |
| IP_flags | 0.57 | 0.52 | 0.63 | 0.49 | 0.41 |
| protocols | 0.74 | 0.64 | 0.54 | 0.97 | 0.64 |
| TCP_length | 0.76 | 0.65 | 0.51 | 0.97 | 0.73 |
| TCP_ack | 0.80 | 0.62 | 0.51 | 0.92 | 0.72 |
| TCP_flags | 0.67 | 0.61 | 0.62 | 0.67 | 0.39 |
| TCP_window_size | 0.75 | 0.66 | 0.56 | 0.97 | 0.71 |
| UDP_length | 0.50 | 0.50 | 0.50 | 0.50 | 0.50 |
| ICMP_type | 0.50 | 0.50 | 0.50 | 0.50 | 0.50 |

## 3. Model reliance: adapted
Permutation importance: F1 drop when ONE feature is shuffled across samples (mean of 3 shuffles). Baseline row = unchanged data (TPR / FPR / F1).

| Feature | IDS2017 | IDS2018 | IDSCLEAN-test | test-a | test-b | test-c | test-d |
|---|---|---|---|---|---|---|---|
| *baseline TPR/FPR/F1* | 1.00/0.01/1.00 | 0.97/0.01/0.98 | 0.54/0.28/0.62 | 0.56/0.45/0.64 | 0.63/0.02/0.77 | 1.00/0.01/1.00 | 0.87/0.23/0.92 |
| timestamp | +0.03 | +0.01 | +0.04 | -0.00 | +0.19 (FPR +0.41) | +0.02 (FPR +0.35) | +0.11 (FPR +0.34) |
| packet_length | +0.02 | +0.00 | +0.05 | +0.10 (FPR -0.09) | +0.25 | +0.01 (FPR +0.16) | +0.03 (FPR +0.07) |
| highest_layer | +0.03 | +0.01 | +0.11 | +0.03 (FPR +0.11) | +0.03 (FPR +0.18) | +0.01 (FPR +0.14) | +0.14 |
| IP_flags | -0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
| protocols | +0.17 (FPR +0.06) | +0.09 | -0.03 | -0.03 | -0.03 | -0.00 | +0.03 (FPR +0.22) |
| TCP_length | +0.06 (FPR +0.11) | +0.00 | +0.02 | +0.09 (FPR -0.07) | +0.26 | +0.00 (FPR +0.16) | +0.02 (FPR +0.09) |
| TCP_ack | +0.00 | +0.00 | +0.04 | +0.00 | +0.01 | +0.01 | +0.00 |
| TCP_flags | +0.00 | +0.00 | +0.00 | -0.00 | -0.00 | +0.00 | -0.00 |
| TCP_window_size | +0.09 (FPR +0.06) | +0.22 (FPR +0.37) | +0.01 | +0.00 | +0.01 | -0.00 | -0.03 |
| UDP_length | +0.00 | -0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
| ICMP_type | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |

## 3. Model reliance: clean
Permutation importance: F1 drop when ONE feature is shuffled across samples (mean of 3 shuffles). Baseline row = unchanged data (TPR / FPR / F1).

| Feature | IDS2017 | IDS2018 | IDSCLEAN-test | test-a | test-b | test-c | test-d |
|---|---|---|---|---|---|---|---|
| *baseline TPR/FPR/F1* | 1.00/0.01/0.99 | 0.97/0.01/0.98 | 0.77/0.15/0.82 | 0.48/0.09/0.64 | 0.08/0.02/0.14 | 1.00/0.03/1.00 | 0.99/0.32/0.97 |
| timestamp | +0.06 | +0.01 | +0.23 (FPR +0.23) | +0.09 (FPR +0.27) | -0.26 (FPR +0.26) | +0.03 (FPR +0.70) | +0.11 (FPR +0.37) |
| packet_length | +0.02 | +0.00 | +0.03 (FPR +0.13) | -0.01 (FPR +0.15) | -0.05 (FPR +0.12) | +0.01 (FPR +0.24) | +0.02 |
| highest_layer | +0.11 | +0.01 | +0.26 | +0.17 (FPR +0.07) | -0.11 (FPR +0.05) | +0.03 (FPR +0.53) | +0.15 |
| IP_flags | -0.00 | +0.00 | -0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
| protocols | +0.28 | +0.07 | +0.12 | +0.07 | -0.06 | +0.00 | +0.18 (FPR -0.12) |
| TCP_length | +0.02 | +0.00 | +0.07 (FPR +0.10) | +0.03 (FPR +0.12) | -0.01 (FPR +0.09) | +0.01 (FPR +0.24) | +0.05 |
| TCP_ack | +0.00 | +0.00 | +0.01 (FPR +0.07) | +0.00 | +0.01 | +0.01 (FPR +0.05) | +0.00 |
| TCP_flags | -0.00 | -0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
| TCP_window_size | +0.17 (FPR +0.07) | +0.13 (FPR +0.15) | +0.01 (FPR +0.06) | +0.01 | -0.02 | +0.01 (FPR +0.45) | +0.02 (FPR +0.13) |
| UDP_length | +0.03 | -0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
| ICMP_type | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
