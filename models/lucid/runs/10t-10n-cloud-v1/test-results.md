# LUCID public model - test results (threshold 0.5)

model: models/lucid/runs/10t-10n-cloud-v1/output/10t-10n-IDS201X-LUCID.h5

| Test set | Samples | DDoS share | ACC | FPR | PPV | TPR | F1 | numpy = TF |
|---|---|---|---|---|---|---|---|---|
| 10t-10n-IDS201X-dataset-balanced-test | 9,213 | 53.3% | 0.9418 | 0.0123 | 0.9882 | 0.9015 | 0.9429 | 9213/9213 same, max diff 4.4e-06 |
|  | TP 4,423 FN 483 FP 53 TN 4,254 | | | | | | | |
| 10t-10n-IDS2017-dataset-test | 19,279 | 50.1% | 0.9966 | 0.0057 | 0.9943 | 0.9990 | 0.9966 | 19279/19279 same, max diff 2.3e-06 |
|  | TP 9,650 FN 10 FP 55 TN 9,564 | | | | | | | |
| 10t-10n-IDS2018-dataset-test | 55,495 | 50.4% | 0.9828 | 0.0111 | 0.9890 | 0.9767 | 0.9828 | 55495/55495 same, max diff 1.9e-06 |
|  | TP 27,324 FN 652 FP 305 TN 27,214 | | | | | | | |
| 10t-10n-IDSGKE-dataset-test | 3,071 | 56.7% | 0.8333 | 0.0233 | 0.9760 | 0.7237 | 0.8311 | 3071/3071 same, max diff 4.4e-06 |
|  | TP 1,260 FN 481 FP 31 TN 1,299 | | | | | | | |
| 10t-10n-IDSLAB-dataset-test | 5,821 | 51.0% | 0.5879 | 0.0596 | 0.8132 | 0.2492 | 0.3815 | 5821/5821 same, max diff 4.9e-06 |
|  | TP 740 FN 2,229 FP 170 TN 2,682 | | | | | | | |
