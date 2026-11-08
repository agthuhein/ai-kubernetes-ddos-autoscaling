#!/usr/bin/env python3
"""Draw one chart for a finished run: replicas over time (+ traffic by verdict).

Usage: python3 analysis/plot_run.py experiments/results/<run-folder>
Writes <run-folder>/chart.png
"""

import csv, json, os, sys
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

d = sys.argv[1]
rows = list(csv.DictReader(open(os.path.join(d, "replicas.csv"))))
rows = [r for r in rows if r["replicas"]]
t0 = int(rows[0]["epoch"])
t = [(int(r["epoch"]) - t0) / 60 for r in rows]
rep = [int(r["replicas"]) for r in rows]

events = list(csv.DictReader(open(os.path.join(d, "events.csv"))))
cfg = open(os.path.join(d, "config.txt")).read().splitlines()
title = cfg[0].split(":", 1)[1].strip()
target = next(
    (l.split(":", 1)[1].strip() for l in cfg if l.startswith("target:")), "pods"
)

traffic = {}
p = os.path.join(d, "prom-traffic_by_verdict.json")
if os.path.exists(p):
    try:
        for s in json.load(open(p))["data"]["result"]:
            v = s["metric"].get("verdict", "total")
            traffic[v] = (
                [(float(x) - t0) / 60 for x, _ in s["values"]],
                [float(y) for _, y in s["values"]],
            )
    except Exception:
        traffic = {}

n = 2 if traffic else 1
fig, axes = plt.subplots(n, 1, figsize=(10, 3.4 * n), sharex=True)
axes = axes if n > 1 else [axes]

ax = axes[0]
ax.step(t, rep, where="post", color="#1565c0", lw=2.2)
ax.set_ylabel(target)
ax.set_ylim(0, 11)
ax.set_yticks(range(0, 11, 2))
ax.grid(alpha=0.3)
ax.set_title(title, fontweight="bold")

if traffic:
    ax2 = axes[1]
    colors = {"legit": "#2e7d32", "attack": "#c62828"}
    for v, (x, y) in sorted(traffic.items()):
        ax2.plot(x, y, color=colors.get(v, "#555"), lw=1.8, label=v)
    ax2.set_ylabel("req/s seen by proxy")
    ax2.grid(alpha=0.3)
    ax2.legend(loc="upper right")

for k, e in enumerate(events):
    x = (int(e["epoch"]) - t0) / 60
    for a in axes:
        a.axvline(x, color="#888", ls="--", lw=1)
    axes[0].text(
        x,
        10.6 - (k % 2) * 0.9,
        " " + e["event"].split("(")[0].strip(),
        fontsize=7.5,
        color="#555",
        rotation=0,
        va="top",
    )
axes[-1].set_xlabel("minutes since run start")
fig.tight_layout()
out = os.path.join(d, "chart.png")
fig.savefig(out, dpi=140)
print("chart:", out)
