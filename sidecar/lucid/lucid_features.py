"""LUCID feature extraction with tshark (fast), for training data AND live detection.

Re-implements the packet parsing of the original LUCID code
(github.com/doriguzzi/lucid-ddos @ 960ef78, lucid_dataset_parser.py:
parse_packet, store_packet, apply_labels) without pyshark, which is far too
slow for live traffic (~440 packets/s vs. ~4000 packets/s at our gateway).
models/lucid/check_features.py verifies that both give identical values.

Per packet, LUCID uses 11 features (same order as LUCID's feature_list):
  timestamp, packet_length, highest_layer, IP_flags, protocols,
  TCP_length, TCP_ack, TCP_flags, TCP_window_size, UDP_length, ICMP_type
Packets are grouped into bi-directional flows (5-tuple) and time windows of
`time_window` seconds; only the first `max_flow_len` packets of a flow per
window are kept. One (flow, window) = one sample for the CNN.

Needs: tshark, numpy (no pyshark, no scikit-learn, no TensorFlow).
"""
import hashlib
import re
import subprocess

import numpy as np

# --- constants copied from LUCID (util_functions.py) ---------------------------
PROTOCOLS = ['arp', 'data', 'dns', 'ftp', 'http', 'icmp', 'ip', 'ssdp', 'ssl', 'telnet', 'tcp', 'udp']
# LUCID uses scikit-learn's CountVectorizer: its columns are the protocols in
# alphabetical order, and each column gets a power of two.
_PROTO_BIT = {p: 1 << i for i, p in enumerate(sorted(PROTOCOLS))}
_TOKEN = re.compile(r'(?u)\b\w\w+\b')            # CountVectorizer's default tokenizer
FEATURE_MAX = [10, 1 << 16, 1 << 32, 1 << 16, 1 << len(PROTOCOLS), 1 << 16, 1 << 32,
               1 << 16, 1 << 16, 1 << 16, 1 << 8]  # [0] (time) is set to the time window

TSHARK_FIELDS = ['frame.time_epoch', 'ip.src', 'ip.dst', 'ip.proto', 'ip.len', 'ip.flags',
                 'frame.protocols', '_ws.short', '_ws.malformed',
                 'tcp.srcport', 'tcp.dstport', 'tcp.len', 'tcp.ack', 'tcp.flags', 'tcp.window_size_value',
                 'udp.srcport', 'udp.dstport', 'udp.length', 'icmp.type']


def tshark_cmd(source, live=False, bpf=None):
    """tshark command that prints one tab-separated line per packet."""
    cmd = ['tshark', '-n', '-l'] + (['-i', source] if live else ['-r', source])
    if bpf:
        cmd += ['-f' if live else '-Y', bpf]
    cmd += ['-T', 'fields', '-E', 'separator=/t', '-E', 'occurrence=f']
    for f in TSHARK_FIELDS:
        cmd += ['-e', f]
    return cmd


def _hash_layer(name):
    return int(hashlib.sha256(name.encode('utf-8')).hexdigest(), 16) % 10 ** 8


_LAYER_HASH = {}


def _highest_layer(protocols, short, malformed):
    # pyshark reports the last layer of the packet; for packets cut by the
    # capture length (snaplen) or broken ones, tshark adds a pseudo-layer.
    if short:
        name = '_WS.SHORT'
    elif malformed:
        name = '_WS.MALFORMED'
    else:
        layers = [p for p in protocols.split(':') if p and p != 'data']
        name = layers[-1].upper() if layers else 'DATA'
    h = _LAYER_HASH.get(name)
    if h is None:
        h = _LAYER_HASH[name] = _hash_layer(name)
    return h


def _protocols_value(protocols):
    seen = set(_TOKEN.findall(protocols.lower()))
    return sum(bit for p, bit in _PROTO_BIT.items() if p in seen)


def parse_line(line):
    """One tshark line -> (id_fwd, id_bwd, features) like LUCID's parse_packet; None if not IPv4."""
    f = line.rstrip('\n').split('\t')
    if len(f) < len(TSHARK_FIELDS) or not f[1] or not f[4]:
        return None
    (ts, src, dst, proto, iplen, ipflags, protocols, short, malformed,
     tsp, tdp, tlen, tack, tflags, twin, usp, udp_, ulen, icmpt) = f[:len(TSHARK_FIELDS)]
    proto = int(proto)
    feats = [float(ts), int(iplen), _highest_layer(protocols, short, malformed),
             int(ipflags, 16), _protocols_value(protocols)]
    sport = dport = 0
    if proto == 6 and tsp:
        sport, dport = int(tsp), int(tdp)
        feats += [int(tlen or 0), int(tack or 0), int(tflags, 16), int(twin or 0), 0, 0]
    elif proto == 17 and usp:
        sport, dport = int(usp), int(udp_)
        feats += [0, 0, 0, 0, int(ulen), 0]
    elif proto == 1:
        feats += [0, 0, 0, 0, 0, int(icmpt or 0)]
    else:
        feats += [0, 0, 0, 0, 0, 0]
        proto = 0
    return (src, sport, dst, dport, proto), (dst, dport, src, sport, proto), feats


class FlowWindows:
    """LUCID's store_packet + time windows: flows[5-tuple][window_start] = list of packet features."""

    def __init__(self, time_window=10, max_flow_len=10):
        self.tw = time_window
        self.n = max_flow_len
        self.window_start = -1.0
        self.flows = {}

    def add(self, parsed):
        if parsed is None:
            return
        idf, idb, feats = parsed
        ts = feats[0]
        if self.window_start == -1 or ts > self.window_start + self.tw:
            self.window_start = ts
        w = self.window_start
        fw, bw = self.flows.get(idf), self.flows.get(idb)
        if fw is not None and w in fw and len(fw[w]) < self.n:
            fw[w].append(feats)
        elif bw is not None and w in bw and len(bw[w]) < self.n:
            bw[w].append(feats)
        elif fw is None and bw is None:
            self.flows[idf] = {w: [feats]}
        elif fw is not None and w not in fw:
            fw[w] = [feats]
        elif bw is not None and w not in bw:
            bw[w] = [feats]
        # else: this flow already has max_flow_len packets in this window -> dropped (as in LUCID)

    def labelled(self, label_fn=None):
        """LUCID's apply_labels: list of (5-tuple, {window: np.array(packets x 11), 'label': 0/1}).
        Time becomes relative to the first packet of each sample."""
        out = []
        for key, wins in self.flows.items():
            d = {'label': int(label_fn(key)) if label_fn else 0}
            for w, pkts in wins.items():
                a = np.array(pkts, dtype=np.float64)
                a[:, 0] -= a[:, 0].min()
                d[w] = a
            out.append((key, d))
        return out


def extract_pcap(pcap, time_window=10, max_flow_len=10, label_fn=None):
    """Whole pcap (also .gz) -> LUCID flows (same structure as LUCID's .data files)."""
    fw = FlowWindows(time_window, max_flow_len)
    p = subprocess.Popen(tshark_cmd(pcap), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1 << 20)
    for line in p.stdout:
        fw.add(parse_line(line))
    p.wait()
    return fw.labelled(label_fn)


def normalize(sample, time_window=10, max_flow_len=10):
    """LUCID's normalize_and_padding for one sample (packets x 11) -> max_flow_len x 11 in [0, 1]."""
    maxs = np.array(FEATURE_MAX, dtype=np.float64)
    maxs[0] = time_window
    s = sample[:max_flow_len]
    with np.errstate(divide='ignore', invalid='ignore'):
        norm = 1.0 - (maxs - s) / maxs          # mins are all 0
    norm = np.nan_to_num(norm)
    return np.pad(norm, ((0, max_flow_len - s.shape[0]), (0, 0)))
