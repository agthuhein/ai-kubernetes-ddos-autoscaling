# LUCID offline evaluation  (threshold 0.5)

## test-a  (32087 samples, 70.9% attack)
numpy vs TensorFlow: max score difference 3.28e-06, same decision for 32087/32087 samples
Per sample (connection x 10 s window):
  accuracy 0.5525  precision 0.7490  TPR (attack caught) 0.5543  FPR (legit flagged) 0.4519  F1 0.6371
  TP 12605  FN 10135  FP 4224  TN 5123
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 12/31 (38.7%)   legit IP-windows wrongly flagged 88/245 (35.9%)
  attacker IPs ever flagged: 1/1;  first flag after attack start: median 5 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 5/5

## test-b  (51494 samples, 90.5% attack)
numpy vs TensorFlow: max score difference 4.58e-06, same decision for 51494/51494 samples
Per sample (connection x 10 s window):
  accuracy 0.6607  precision 0.9979  TPR (attack caught) 0.6263  FPR (legit flagged) 0.0127  F1 0.7696
  TP 29182  FN 17412  FP 62  TN 4838
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 737/992 (74.3%)   legit IP-windows wrongly flagged 0/245 (0.0%)
  attacker IPs ever flagged: 32/32;  first flag after attack start: median 1 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 0/5

## test-c  (127341 samples, 96.2% attack)
numpy vs TensorFlow: max score difference 1.17e-06, same decision for 127341/127341 samples
Per sample (connection x 10 s window):
  accuracy 0.9983  precision 0.9995  TPR (attack caught) 0.9987  FPR (legit flagged) 0.0118  F1 0.9991
  TP 122279  FN 162  FP 58  TN 4842
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 31/31 (100.0%)   legit IP-windows wrongly flagged 0/245 (0.0%)
  attacker IPs ever flagged: 1/1;  first flag after attack start: median 1 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 0/5

## test-d  (161234 samples, 87.0% attack)
numpy vs TensorFlow: max score difference 4.63e-06, same decision for 161234/161234 samples
Per sample (connection x 10 s window):
  accuracy 0.8597  precision 0.9623  TPR (attack caught) 0.8729  FPR (legit flagged) 0.2285  F1 0.9154
  TP 122406  FN 17823  FP 4799  TN 16206
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 991/992 (99.9%)   legit IP-windows wrongly flagged 44/245 (18.0%)
  attacker IPs ever flagged: 32/32;  first flag after attack start: median 2 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 5/5
