# LUCID public model - test results (threshold 0.5)

model: models/lucid/runs/10t-10n-clean-v1/output/10t-10n-IDS201X-LUCID.h5

| Test set | Samples | DDoS share | ACC | FPR | PPV | TPR | F1 | numpy = TF |
|---|---|---|---|---|---|---|---|---|
| 10t-10n-IDS201X-dataset-balanced-test | 8,328 | 53.5% | 0.9298 | 0.0488 | 0.9555 | 0.9112 | 0.9328 | 8328/8328 same, max diff 1.3e-06 |
|  | TP 4,062 FN 396 FP 189 TN 3,681 | | | | | | | |
| 10t-10n-IDS2017-dataset-test | 19,279 | 50.1% | 0.9946 | 0.0091 | 0.9910 | 0.9983 | 0.9946 | 19279/19279 same, max diff 9.8e-07 |
|  | TP 9,644 FN 16 FP 88 TN 9,531 | | | | | | | |
| 10t-10n-IDS2018-dataset-test | 55,495 | 50.4% | 0.9812 | 0.0111 | 0.9889 | 0.9736 | 0.9812 | 55495/55495 same, max diff 1.2e-06 |
|  | TP 27,238 FN 738 FP 306 TN 27,213 | | | | | | | |
| 10t-10n-IDSCLEAN-dataset-test | 2,776 | 59.1% | 0.8008 | 0.1480 | 0.8820 | 0.7654 | 0.8196 | 2776/2776 same, max diff 1.3e-06 |
|  | TP 1,256 FN 385 FP 168 TN 967 | | | | | | | |
