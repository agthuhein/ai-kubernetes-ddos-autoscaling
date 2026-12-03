"""Join several LUCID .data files (pickled lists of flows) into one.

Used for IDS2018: victim capture (attack + a little benign) + other machines of the
same day (benign), so that LUCID's --preprocess_file sees one IDS2018 dataset, as in
the paper. Nothing inside the flows is changed.

usage: python3 merge_data.py <out.data> <in.data> [<in.data> ...]
"""
import pickle, sys

out, ins = sys.argv[1], sys.argv[2:]
flows = []
for f in ins:
    part = pickle.load(open(f, 'rb'))
    n = sum(len(d) - 1 for _, d in part); a = sum(len(d) - 1 for _, d in part if d['label'])
    print(f"  {f}: {len(part)} flows, {n} samples ({a} DDoS, {n - a} benign)")
    flows += part
n = sum(len(d) - 1 for _, d in flows); a = sum(len(d) - 1 for _, d in flows if d['label'])
pickle.dump(flows, open(out, 'wb'))
print(f"MERGED: {len(flows)} flows, {n} samples ({a} DDoS, {n - a} benign) -> {out}")
