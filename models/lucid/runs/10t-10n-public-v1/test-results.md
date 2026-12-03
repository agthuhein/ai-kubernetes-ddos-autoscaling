# LUCID public model - test results (threshold 0.5)

model: models/lucid/runs/10t-10n-public-v1/output/10t-10n-IDS201X-LUCID.h5

| Test set | Samples | DDoS share | ACC | FPR | PPV | TPR | F1 | numpy = TF |
|---|---|---|---|---|---|---|---|---|
| 10t-10n-IDS201X-dataset-balanced-test | 38,558 | 50.3% | 0.9964 | 0.0071 | 0.9930 | 0.9999 | 0.9965 | 38558/38558 same, max diff 1.8e-06 |
|  | TP 19,379 FN 1 FP 137 TN 19,041 | | | | | | | |
| 10t-10n-IDS2017-dataset-test | 19,279 | 50.1% | 0.9981 | 0.0038 | 0.9962 | 1.0000 | 0.9981 | 19279/19279 same, max diff 1.8e-06 |
|  | TP 9,660 FN 0 FP 37 TN 9,582 | | | | | | | |
| 10t-10n-IDS2018-dataset-test | 55,495 | 50.4% | 0.9958 | 0.0084 | 0.9918 | 0.9999 | 0.9958 | 55495/55495 same, max diff 8.8e-07 |
|  | TP 27,972 FN 4 FP 231 TN 27,288 | | | | | | | |
