# LUCID offline evaluation  (threshold 0.5)

## test-a  (13533 samples, 63.8% attack)
numpy vs TensorFlow: max score difference 1.15e-06, same decision for 13533/13533 samples
Per sample (connection x 10 s window):
  accuracy 0.8699  precision 0.9362  TPR (attack caught) 0.8544  FPR (legit flagged) 0.1027  F1 0.8934
  TP 7376  FN 1257  FP 503  TN 4397
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 26/31 (83.9%)   legit IP-windows wrongly flagged 5/245 (2.0%)
  attacker IPs ever flagged: 1/1;  first flag after attack start: median 1 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 5/5

## test-b  (57147 samples, 81.6% attack)
numpy vs TensorFlow: max score difference 2.96e-06, same decision for 57147/57147 samples
Per sample (connection x 10 s window):
  accuracy 0.6801  precision 0.9465  TPR (attack caught) 0.6444  FPR (legit flagged) 0.1614  F1 0.7668
  TP 30049  FN 16585  FP 1697  TN 8816
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 722/992 (72.8%)   legit IP-windows wrongly flagged 27/245 (11.0%)
  attacker IPs ever flagged: 32/32;  first flag after attack start: median 1 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 5/5
