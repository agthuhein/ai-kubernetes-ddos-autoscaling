"""Check: our tshark extractor (sidecar/lucid/lucid_features.py) gives exactly the
same samples as LUCID's original pyshark parser (lucid_dataset_parser.process_pcap).

usage: python check_features.py <lucid-src dir> <pcap> <attack_cidr> <gateway_ip> [reference.pkl]
"""
import ipaddress, os, pickle, sys, time
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'sidecar', 'lucid'))
import lucid_features as LF

src, pcap, attack_cidr, gw = sys.argv[1:5]
ref_file = sys.argv[5] if len(sys.argv) > 5 else None
TW, N = 10, 10

if ref_file and os.path.exists(ref_file):
    ref = pickle.load(open(ref_file, 'rb'))
else:
    sys.path.insert(0, src)
    import lucid_dataset_parser as P
    t = time.time(); ref = []
    P.process_pcap(pcap, None, P.parse_labels(None, attack_cidr, gw), N, ref, 0, 'all', TW)
    print(f"LUCID original parser: {time.time()-t:.1f} s")

net = ipaddress.ip_network(attack_cidr)
def label(k):
    return int((ipaddress.ip_address(k[0]) in net and k[2] == gw) or (ipaddress.ip_address(k[2]) in net and k[0] == gw))
t = time.time()
ours = LF.extract_pcap(pcap, TW, N, label)
print(f"our tshark extractor:  {time.time()-t:.1f} s")

R = {k: v for k, v in ref}; O = {k: v for k, v in ours}
assert set(R) == set(O), f"different flows: only LUCID {len(set(R)-set(O))}, only ours {len(set(O)-set(R))}"
samples = packets = 0; bad = {}
names = ['time', 'pkt_len', 'highest_layer', 'ip_flags', 'protocols', 'tcp_len', 'tcp_ack', 'tcp_flags', 'tcp_win', 'udp_len', 'icmp']
for k in R:
    assert R[k]['label'] == O[k]['label'], ('label', k)
    assert set(R[k]) == set(O[k]), ('windows', k)
    for w in R[k]:
        if w == 'label': continue
        a, b = np.asarray(R[k][w], dtype=float), np.asarray(O[k][w], dtype=float)
        assert a.shape == b.shape, ('shape', k, w, a.shape, b.shape)
        samples += 1; packets += a.shape[0]
        for j in range(11):
            if not np.allclose(a[:, j], b[:, j], rtol=0, atol=1e-6):
                bad[names[j]] = bad.get(names[j], 0) + 1
print(f"flows {len(R)}  samples {samples}  packets {packets}  attack flows {sum(v['label'] for v in R.values())}")
print("IDENTICAL" if not bad else f"DIFFERENCES (samples per feature): {bad}")
