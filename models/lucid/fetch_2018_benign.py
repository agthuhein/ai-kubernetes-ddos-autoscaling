
import argparse, os, random

URL = ("https://cse-cic-ids2018.s3.ca-central-1.amazonaws.com/"
       "Original%20Network%20Traffic%20and%20Log%20data/Wednesday-21-02-2018/pcap.zip")
VICTIM = '172.31.69.28'

ap = argparse.ArgumentParser()
ap.add_argument('--list', default='data/public/cse-cic-ids2018/zip-list.txt', help='output of remotezip -l')
ap.add_argument('--out', default='data/public/cse-cic-ids2018/benign')
ap.add_argument('--n', type=int, default=10)
ap.add_argument('--seed', type=int, default=42)
ap.add_argument('--download', action='store_true')
a = ap.parse_args()

files = []
for line in open(a.list):
    parts = line.split()
    if len(parts) < 4 or not parts[0].isdigit():
        continue
    size, name = int(parts[0]), ' '.join(parts[3:])
    if size > 0 and name.startswith('pcap/') and VICTIM not in name:
        files.append((name, size))
files.sort()
random.Random(a.seed).shuffle(files)
chosen = files[:a.n]

print(f"{len(files)} non-victim captures in the zip; chosen {len(chosen)} (seed {a.seed}):")
for name, size in chosen:
    have = os.path.exists(os.path.join(a.out, name))
    print(f"  {size / 1e6:8.0f} MB  {name}{'   (already downloaded)' if have else ''}")
print(f"total {sum(s for _, s in chosen) / 1e9:.2f} GB")

if a.download:
    from remotezip import RemoteZip
    os.makedirs(a.out, exist_ok=True)
    with RemoteZip(URL) as z:
        for i, (name, size) in enumerate(chosen, 1):
            dest = os.path.join(a.out, name)
            if os.path.exists(dest) and os.path.getsize(dest) == size:
                continue
            print(f"[{i}/{len(chosen)}] downloading {name} ({size / 1e6:.0f} MB) ...", flush=True)
            z.extract(name, path=a.out)
    print("done ->", os.path.join(a.out, 'pcap'))
