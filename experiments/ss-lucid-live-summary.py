#!/usr/bin/env python3
"""Exp 4-6: what the LIVE LUCID detector decided, from its own log (one JSON line per 10 s window).

usage: ss-lucid-live-summary.py <lucid.log> <ATTACK_CIDR> <LEGIT_CIDR> <attack_start_epoch> <attack_end_epoch>
Prints a short markdown block for summary.md: samples flagged, attacker / legit IPs on the
block list, time from attack start until the first attacker IP was listed, processing time.
"""
import ipaddress, json, sys

log, acidr, lcidr, ta, tb = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4]), float(sys.argv[5])
A, L = ipaddress.ip_network(acidr), ipaddress.ip_network(lcidr)
inside = lambda ip, net: ipaddress.ip_address(ip) in net
wins = []
for line in open(log, errors='replace'):
    line = line.strip()
    if line.startswith('{') and '"window_start"' in line:
        try:
            wins.append(json.loads(line))
        except ValueError:
            pass
if not wins:
    print("no LUCID window lines found in", log); sys.exit(0)

att_ips, leg_ips, att_listed, leg_listed = set(), set(), {}, {}
s_att = f_att = s_leg = f_leg = 0
win_att = win_att_listed = 0
proc, lag = [], []
for w in wins:
    t = w['window_start']; proc.append(w.get('process_s', 0))
    if 'lag_s' in w:
        lag.append(w['lag_s'])
    for ip, (tot, bad) in w.get('ips', {}).items():
        if inside(ip, A):
            att_ips.add(ip); s_att += tot; f_att += bad
        elif inside(ip, L):
            leg_ips.add(ip); s_leg += tot; f_leg += bad
    on = w.get('on_list', [])
    for ip in on:
        if inside(ip, A):
            att_listed.setdefault(ip, t)
        elif inside(ip, L):
            leg_listed.setdefault(ip, t)
    if ta <= t <= tb:
        win_att += 1
        win_att_listed += any(inside(ip, A) for ip in on)

first = [t - ta for t in att_listed.values() if t >= ta - 10]
proc.sort()
print(f"windows: {len(wins)} (10 s each)   model per window: median {proc[len(proc)//2]*1000:.0f} ms, max {proc[-1]*1000:.0f} ms")
if lag:
    lag.sort()
    print(f"delay after the end of a window until LUCID decided: median {lag[len(lag)//2]:.1f} s, max {lag[-1]:.1f} s"
          + ("   <- detector fell behind real time" if lag[-1] > 10 else ""))
print(f"attack connections (samples) flagged: {f_att:,} of {s_att:,} ({f_att / max(1, s_att):.1%})")
print(f"legit connections (samples) flagged:  {f_leg:,} of {s_leg:,} ({f_leg / max(1, s_leg):.1%})")
print(f"attacker IPs ever on the block list:  {len(att_listed)} of {len(att_ips)}"
      + (f"   first listed {min(first):.0f} s after attack start (window start)" if first else ""))
print(f"legit IPs ever on the block list:     {len(leg_listed)} of {len(leg_ips)}"
      + (f"   ({', '.join(sorted(leg_listed))})" if leg_listed else ""))
print(f"attack windows with an attacker IP on the list: {win_att_listed} of {win_att}")
