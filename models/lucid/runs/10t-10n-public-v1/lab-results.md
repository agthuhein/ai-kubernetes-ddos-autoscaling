# LUCID offline evaluation  (threshold 0.5)

## test-a  (32087 samples, 70.9% attack)
numpy vs TensorFlow: max score difference 2.47e-06, same decision for 32087/32087 samples
Per sample (connection x 10 s window):
  accuracy 0.3435  precision 0.9544  TPR (attack caught) 0.0774  FPR (legit flagged) 0.0090  F1 0.1431
  TP 1759  FN 20981  FP 84  TN 9263
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 0/31 (0.0%)   legit IP-windows wrongly flagged 0/245 (0.0%)
  attacker IPs ever flagged: 0/1
  legit IPs ever flagged: 0/5

## test-b  (51494 samples, 90.5% attack)
numpy vs TensorFlow: max score difference 1.85e-06, same decision for 51494/51494 samples
Per sample (connection x 10 s window):
  accuracy 0.1392  precision 1.0000  TPR (attack caught) 0.0486  FPR (legit flagged) 0.0000  F1 0.0928
  TP 2266  FN 44328  FP 0  TN 4900
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 5/992 (0.5%)   legit IP-windows wrongly flagged 0/245 (0.0%)
  attacker IPs ever flagged: 5/32;  first flag after attack start: median 31 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 0/5

## test-c  (127341 samples, 96.2% attack)
numpy vs TensorFlow: max score difference 2.16e-06, same decision for 127341/127341 samples
Per sample (connection x 10 s window):
  accuracy 0.0406  precision 1.0000  TPR (attack caught) 0.0022  FPR (legit flagged) 0.0000  F1 0.0044
  TP 273  FN 122168  FP 0  TN 4900
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 0/31 (0.0%)   legit IP-windows wrongly flagged 0/245 (0.0%)
  attacker IPs ever flagged: 0/1
  legit IPs ever flagged: 0/5

## test-d  (161234 samples, 87.0% attack)
numpy vs TensorFlow: max score difference 2.00e-06, same decision for 161234/161234 samples
Per sample (connection x 10 s window):
  accuracy 0.2485  precision 0.9559  TPR (attack caught) 0.1426  FPR (legit flagged) 0.0439  F1 0.2481
  TP 19990  FN 120239  FP 922  TN 20083
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 11/992 (1.1%)   legit IP-windows wrongly flagged 0/245 (0.0%)
  attacker IPs ever flagged: 11/32;  first flag after attack start: median 302 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 0/5
