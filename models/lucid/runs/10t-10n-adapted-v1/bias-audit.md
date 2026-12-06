# LUCID bias audit

Lab dataset: IDSLAB. Models: public (models/lucid/runs/10t-10n-public-v1/weights.npz), adapted (models/lucid/runs/10t-10n-adapted-v1/weights.npz)

## 1. Does the feature reveal the environment? (public vs SeatSurge lab)
Balanced accuracy of a classifier that sees ONLY this feature (5-fold CV). 0.50 = no, 1.00 = fully.

| Feature | benign samples | attack samples |
|---|---|---|
| timestamp | 0.98 | 0.99 |
| packet_length | 1.00 | 1.00 |
| highest_layer | 0.99 | 0.99 |
| IP_flags | 0.86 | 0.61 |
| protocols | 0.98 | 1.00 |
| TCP_length | 0.99 | 0.99 |
| TCP_ack | 0.97 | 1.00 |
| TCP_flags | 0.97 | 0.99 |
| TCP_window_size | 1.00 | 1.00 |
| UDP_length | 0.65 | 0.51 |
| ICMP_type | 0.50 | 0.50 |

## 2. Label signal inside the lab: one-feature classifier, trained on IDSLAB train
Balanced accuracy on IDSLAB test and on the recordings never used for training (0.50 = no signal).

| Feature | IDSLAB test | test-a | test-b | test-c | test-d |
|---|---|---|---|---|---|
| timestamp | 0.82 | 0.56 | 0.89 | 0.98 | 0.83 |
| packet_length | 0.84 | 0.77 | 0.69 | 0.50 | 0.50 |
| highest_layer | 0.79 | 0.59 | 0.51 | 0.49 | 0.53 |
| IP_flags | 0.58 | 0.52 | 0.55 | 0.49 | 0.53 |
| protocols | 0.77 | 0.59 | 0.52 | 0.73 | 0.66 |
| TCP_length | 0.84 | 0.78 | 0.69 | 0.49 | 0.52 |
| TCP_ack | 0.84 | 0.62 | 0.57 | 0.50 | 0.54 |
| TCP_flags | 0.68 | 0.54 | 0.49 | 0.85 | 0.78 |
| TCP_window_size | 0.78 | 0.65 | 0.52 | 0.99 | 0.84 |
| UDP_length | 0.50 | 0.50 | 0.50 | 0.50 | 0.50 |
| ICMP_type | 0.50 | 0.50 | 0.50 | 0.50 | 0.50 |

## 3. Model reliance: public
Permutation importance: F1 drop when ONE feature is shuffled across samples (mean of 3 shuffles). Baseline row = unchanged data (TPR / FPR / F1).

| Feature | IDS2017 | IDS2018 | IDSLAB-test | test-a | test-b | test-c | test-d |
|---|---|---|---|---|---|---|---|
| *baseline TPR/FPR/F1* | 1.00/0.00/1.00 | 1.00/0.01/1.00 | 0.09/0.03/0.16 | 0.08/0.01/0.14 | 0.05/0.00/0.09 | 0.00/0.00/0.00 | 0.14/0.04/0.25 |
| timestamp | +0.02 | +0.01 | -0.05 (FPR +0.06) | -0.09 | -0.06 (FPR +0.05) | +0.00 | +0.08 (FPR +0.13) |
| packet_length | +0.11 (FPR +0.07) | +0.00 | +0.04 | +0.10 | +0.07 | +0.00 | +0.10 |
| highest_layer | +0.17 | +0.01 | +0.02 | +0.06 | +0.07 | +0.00 | +0.07 |
| IP_flags | +0.00 | -0.00 | -0.00 | -0.00 | +0.00 | +0.00 | +0.00 |
| protocols | +0.16 (FPR +0.30) | +0.25 (FPR +0.42) | -0.26 (FPR +0.16) | -0.08 | -0.05 | -0.00 | -0.06 (FPR +0.19) |
| TCP_length | +0.13 (FPR +0.21) | +0.00 | +0.04 | +0.11 | +0.06 | +0.00 | +0.13 |
| TCP_ack | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
| TCP_flags | -0.00 | +0.01 | +0.00 | +0.00 | +0.00 | +0.00 | +0.01 |
| TCP_window_size | +0.14 | +0.38 (FPR +0.12) | -0.07 | -0.03 | -0.03 | -0.04 | +0.03 |
| UDP_length | +0.00 | -0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
| ICMP_type | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |

## 3. Model reliance: adapted
Permutation importance: F1 drop when ONE feature is shuffled across samples (mean of 3 shuffles). Baseline row = unchanged data (TPR / FPR / F1).

| Feature | IDS2017 | IDS2018 | IDSLAB-test | test-a | test-b | test-c | test-d |
|---|---|---|---|---|---|---|---|
| *baseline TPR/FPR/F1* | 1.00/0.01/1.00 | 0.97/0.01/0.98 | 0.97/0.29/0.86 | 0.56/0.45/0.64 | 0.62/0.01/0.77 | 1.00/0.01/1.00 | 0.87/0.24/0.91 |
| timestamp | +0.03 | +0.01 | +0.20 (FPR +0.18) | -0.00 | +0.19 (FPR +0.42) | +0.02 (FPR +0.32) | +0.11 (FPR +0.35) |
| packet_length | +0.02 | +0.00 | +0.08 (FPR +0.06) | +0.10 (FPR -0.09) | +0.25 | +0.01 (FPR +0.14) | +0.03 (FPR +0.07) |
| highest_layer | +0.03 | +0.01 | +0.22 | +0.04 (FPR +0.11) | +0.03 (FPR +0.17) | +0.01 (FPR +0.12) | +0.14 |
| IP_flags | -0.00 | +0.00 | -0.00 | +0.00 | +0.00 | +0.00 | -0.00 |
| protocols | +0.18 (FPR +0.06) | +0.08 | +0.11 (FPR +0.09) | -0.03 | -0.03 | -0.00 | +0.03 (FPR +0.22) |
| TCP_length | +0.06 (FPR +0.11) | +0.00 | +0.08 (FPR +0.10) | +0.09 (FPR -0.08) | +0.26 | +0.00 (FPR +0.14) | +0.02 (FPR +0.09) |
| TCP_ack | +0.00 | +0.00 | +0.01 | +0.01 | +0.01 | +0.01 | +0.00 |
| TCP_flags | +0.00 | +0.00 | +0.00 | -0.00 | -0.00 | +0.00 | -0.00 |
| TCP_window_size | +0.09 (FPR +0.06) | +0.23 (FPR +0.37) | +0.07 | +0.00 | +0.01 | -0.00 | -0.04 |
| UDP_length | +0.00 | -0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
| ICMP_type | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 | +0.00 |
