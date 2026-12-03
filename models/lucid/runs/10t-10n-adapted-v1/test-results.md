# LUCID public model - test results (threshold 0.5)

model: models/lucid/runs/10t-10n-adapted-v1/output/10t-10n-IDS201X-LUCID.h5

| Test set | Samples | DDoS share | ACC | FPR | PPV | TPR | F1 | numpy = TF |
|---|---|---|---|---|---|---|---|---|
| 10t-10n-IDS201X-dataset-balanced-test | 17,463 | 49.6% | 0.9430 | 0.1005 | 0.9063 | 0.9871 | 0.9450 | 17463/17463 same, max diff 1.8e-06 |
|  | TP 8,552 FN 112 FP 884 TN 7,915 | | | | | | | |
| 10t-10n-IDS2017-dataset-test | 19,279 | 50.1% | 0.9954 | 0.0075 | 0.9926 | 0.9982 | 0.9954 | 19279/19279 same, max diff 1.2e-06 |
|  | TP 9,643 FN 17 FP 72 TN 9,547 | | | | | | | |
| 10t-10n-IDS2018-dataset-test | 55,495 | 50.4% | 0.9814 | 0.0112 | 0.9888 | 0.9741 | 0.9814 | 55495/55495 same, max diff 1.1e-06 |
|  | TP 27,251 FN 725 FP 309 TN 27,210 | | | | | | | |
| 10t-10n-IDSLAB-dataset-test | 5,821 | 51.0% | 0.8418 | 0.2879 | 0.7775 | 0.9663 | 0.8617 | 5821/5821 same, max diff 1.8e-06 |
|  | TP 2,869 FN 100 FP 821 TN 2,031 | | | | | | | |
