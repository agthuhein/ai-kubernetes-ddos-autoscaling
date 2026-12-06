# LUCID offline evaluation  (threshold 0.5)

## test-a  (32087 samples, 70.9% attack)
numpy vs TensorFlow: max score difference 2.09e-06, same decision for 32087/32087 samples
Per sample (connection x 10 s window):
  accuracy 0.6094  precision 0.9303  TPR (attack caught) 0.4852  FPR (legit flagged) 0.0885  F1 0.6377
  TP 11033  FN 11707  FP 827  TN 8520
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 16/31 (51.6%)   legit IP-windows wrongly flagged 12/245 (4.9%)
  attacker IPs ever flagged: 1/1;  first flag after attack start: median 5 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 5/5

## test-b  (51494 samples, 90.5% attack)
numpy vs TensorFlow: max score difference 1.61e-06, same decision for 51494/51494 samples
Per sample (connection x 10 s window):
  accuracy 0.1640  precision 0.9771  TPR (attack caught) 0.0779  FPR (legit flagged) 0.0173  F1 0.1443
  TP 3631  FN 42963  FP 85  TN 4815
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 105/992 (10.6%)   legit IP-windows wrongly flagged 0/245 (0.0%)
  attacker IPs ever flagged: 32/32;  first flag after attack start: median 1 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 0/5

## test-c  (127341 samples, 96.2% attack)
numpy vs TensorFlow: max score difference 1.78e-06, same decision for 127341/127341 samples
Per sample (connection x 10 s window):
  accuracy 0.9990  precision 0.9991  TPR (attack caught) 0.9999  FPR (legit flagged) 0.0218  F1 0.9995
  TP 122426  FN 15  FP 107  TN 4793
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 31/31 (100.0%)   legit IP-windows wrongly flagged 0/245 (0.0%)
  attacker IPs ever flagged: 1/1;  first flag after attack start: median 1 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 0/5

## test-d  (161234 samples, 87.0% attack)
numpy vs TensorFlow: max score difference 3.45e-06, same decision for 161234/161234 samples
Per sample (connection x 10 s window):
  accuracy 0.9536  precision 0.9544  TPR (attack caught) 0.9941  FPR (legit flagged) 0.3171  F1 0.9739
  TP 139405  FN 824  FP 6660  TN 14345
Per client IP x window (majority rule, as the proxy would block):
  attack IP-windows caught 992/992 (100.0%)   legit IP-windows wrongly flagged 50/245 (20.4%)
  attacker IPs ever flagged: 32/32;  first flag after attack start: median 2 s (window start; + up to 10 s until the window closes)
  legit IPs ever flagged: 5/5
