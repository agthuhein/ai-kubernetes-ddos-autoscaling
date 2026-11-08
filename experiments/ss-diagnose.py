#!/usr/bin/env python3
"""Explain a finished SeatSurge run: where did the time and the CPU go?

Usage:  python3 experiments/ss-diagnose.py experiments/results/<run-folder>
        (make diagnose RUN=experiments/results/<run-folder>)

Reads the run window from events.csv and asks Prometheus (through kubectl)
for, over the whole run:
  1. requests per endpoint and HTTP status (k6, legit traffic)
  2. worst P95 latency per endpoint (k6)
  3. CPU per pod: average, peak and how often the CPU limit throttled it
  4. peak memory per pod
  5. peak traffic per backend seen by the detector proxy
Prints the tables and saves them to <run-folder>/diagnose.txt
"""

import csv
import json
import os
import subprocess
import sys
import urllib.parse

PROM = "/api/v1/namespaces/monitoring/services/kps-prometheus:9090/proxy/api/v1/query"


def query(promql, at):
    """Instant query at time 'at'. Returns a list of (labels, value)."""
    url = f"{PROM}?query={urllib.parse.quote(promql)}&time={at}"
    try:
        raw = subprocess.run(
            ["kubectl", "get", "--raw", url],
            capture_output=True,
            text=True,
            timeout=60,
            check=True,
        ).stdout
        result = json.loads(raw)["data"]["result"]
    except Exception as err:  # noqa: BLE001 - show the problem, keep going
        print(f"  (query failed: {err})")
        return []
    return [(r["metric"], float(r["value"][1])) for r in result]


def table(title, header, rows, out):
    lines = ["", f"== {title} =="]
    widths = (
        [max(len(str(x)) for x in col) for col in zip(header, *rows)]
        if rows
        else [len(h) for h in header]
    )
    fmt = "  ".join(
        f"{{:<{w}}}" if i == 0 else f"{{:>{w}}}" for i, w in enumerate(widths)
    )
    lines.append(fmt.format(*header))
    lines += [fmt.format(*r) for r in rows] if rows else ["  (no data)"]
    text = "\n".join(lines)
    print(text)
    out.append(text)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    folder = sys.argv[1]
    events = list(csv.DictReader(open(os.path.join(folder, "events.csv"))))
    t0 = int(events[0]["epoch"])
    t1 = int(events[-1]["epoch"])
    win = f"{t1 - t0}s"
    out = [f"Run: {folder}  ({t1 - t0} s)"]
    print(out[0])

    # 1. requests per endpoint and status
    rows = {}
    for m, v in query(
        f'sum by (name, status) (increase(k6_http_reqs_total{{traffic="legit"}}[{win}]))',
        t1,
    ):
        rows.setdefault(m.get("name", "?"), {})[m.get("status", "?")] = v
    statuses = sorted({s for r in rows.values() for s in r})
    table(
        "1. legit requests per endpoint and HTTP status (0 = no answer / timeout)",
        ["endpoint"] + statuses + ["total"],
        [
            [n] + [f"{r.get(s, 0):.0f}" for s in statuses] + [f"{sum(r.values()):.0f}"]
            for n, r in sorted(rows.items(), key=lambda x: -sum(x[1].values()))
        ],
        out,
    )

    # 2. worst P95 per endpoint
    res = query(
        f'max by (name) (max_over_time(k6_http_req_duration_p95{{traffic="legit"}}[{win}]))',
        t1,
    )
    table(
        "2. worst P95 latency per endpoint (k6)",
        ["endpoint", "worst P95"],
        [
            [m.get("name", "?"), f"{v * 1000:.0f} ms"]
            for m, v in sorted(res, key=lambda x: -x[1])
        ],
        out,
    )

    # 3. CPU per pod (seatsurge + k6) and throttling
    sel = 'namespace=~"seatsurge|loadgen",container!="",container!="POD"'
    cpu = f"sum by (namespace, pod) (rate(container_cpu_usage_seconds_total{{{sel}}}[1m]))"
    avg = {m["pod"]: v for m, v in query(f"avg_over_time(({cpu})[{win}:15s])", t1)}
    peak = {m["pod"]: v for m, v in query(f"max_over_time(({cpu})[{win}:15s])", t1)}
    thr = {
        m["pod"]: v
        for m, v in query(
            f"sum by (pod) (increase(container_cpu_cfs_throttled_periods_total{{{sel}}}[{win}]))"
            f" / sum by (pod) (increase(container_cpu_cfs_periods_total{{{sel}}}[{win}]))",
            t1,
        )
    }
    table(
        "3. CPU per pod (1000m = 1 CPU; throttled = % of time the CPU limit held it back)",
        ["pod", "avg", "peak", "throttled"],
        [
            [
                p,
                f"{avg.get(p, 0) * 1000:.0f}m",
                f"{peak[p] * 1000:.0f}m",
                f"{thr[p] * 100:.0f}%" if p in thr else "-",
            ]
            for p in sorted(peak, key=lambda x: -peak[x])
        ],
        out,
    )

    # 4. memory per pod
    res = query(
        f"max by (pod) (max_over_time(container_memory_working_set_bytes{{{sel}}}[{win}]))",
        t1,
    )
    table(
        "4. peak memory per pod",
        ["pod", "peak"],
        [
            [m["pod"], f"{v / 2**20:.0f} Mi"]
            for m, v in sorted(res, key=lambda x: -x[1])
        ],
        out,
    )

    # 5. traffic per backend at the gateway
    res = query(
        f'max_over_time((sum by (backend, verdict) (rate(proxy_requests_total{{namespace="seatsurge"}}[30s])))[{win}:15s])',
        t1,
    )
    table(
        "5. peak req/s per backend seen by the detector proxy",
        ["backend", "verdict", "peak req/s"],
        [
            [m.get("backend", "?"), m.get("verdict", "?"), f"{v:.0f}"]
            for m, v in sorted(res, key=lambda x: -x[1])
        ],
        out,
    )

    # 6. why did the Java services fail? (Spring Boot / Micrometer metrics)
    ns = 'namespace="seatsurge"'
    res = query(
        f'sum by (pod, uri, status, exception) (increase(http_server_requests_seconds_count{{{ns},status=~"5.."}}[{win}]))',
        t1,
    )
    table(
        "6. server errors inside the services (exception = Java error type)",
        ["pod", "uri", "status", "exception", "count"],
        [
            [
                m.get("pod", "?"),
                m.get("uri", "?"),
                m.get("status", "?"),
                m.get("exception", "?"),
                f"{v:.0f}",
            ]
            for m, v in sorted(res, key=lambda x: -x[1])
            if v >= 1
        ][:15],
        out,
    )

    # 7. database connection pool (HikariCP) per pod
    def per_pod(promql):
        return {m.get("pod", "?"): v for m, v in query(promql, t1)}

    pool_max = per_pod(
        f"max by (pod) (max_over_time(hikaricp_connections_max{{{ns}}}[{win}]))"
    )
    active = per_pod(
        f"max by (pod) (max_over_time(hikaricp_connections_active{{{ns}}}[{win}]))"
    )
    pending = per_pod(
        f"max by (pod) (max_over_time(hikaricp_connections_pending{{{ns}}}[{win}]))"
    )
    timeouts = per_pod(
        f"sum by (pod) (increase(hikaricp_connections_timeout_total{{{ns}}}[{win}]))"
    )
    wait = per_pod(
        f"max by (pod) (max_over_time(hikaricp_connections_acquire_seconds_max{{{ns}}}[{win}]))"
    )
    table(
        "7. database connection pool per pod (pending = requests waiting for a connection)",
        ["pod", "pool size", "peak active", "peak pending", "longest wait", "timeouts"],
        [
            [
                p,
                f"{pool_max.get(p, 0):.0f}",
                f"{active.get(p, 0):.0f}",
                f"{pending.get(p, 0):.0f}",
                f"{wait.get(p, 0) * 1000:.0f} ms",
                f"{timeouts.get(p, 0):.0f}",
            ]
            for p in sorted(pool_max)
        ],
        out,
    )

    # 8. JVM: garbage collector, heap size, GC pauses
    gc_time = query(
        f"sum by (pod, gc) (increase(jvm_gc_pause_seconds_sum{{{ns}}}[{win}]))", t1
    )
    gc_max = {
        (m.get("pod"), m.get("gc")): v
        for m, v in query(
            f"max by (pod, gc) (max_over_time(jvm_gc_pause_seconds_max{{{ns}}}[{win}]))",
            t1,
        )
    }
    heap = per_pod(
        f'max by (pod) (sum by (pod) (jvm_memory_max_bytes{{{ns},area="heap"}}))'
    )
    table(
        "8. JVM garbage collection (gc = collector the JVM chose; heap = max heap size)",
        ["pod", "gc", "heap max", "total GC pause", "longest pause"],
        [
            [
                m.get("pod", "?"),
                m.get("gc", "?"),
                f"{heap.get(m.get('pod'), 0) / 2**20:.0f} Mi",
                f"{v:.1f} s",
                f"{gc_max.get((m.get('pod'), m.get('gc')), 0) * 1000:.0f} ms",
            ]
            for m, v in sorted(gc_time, key=lambda x: -x[1])
        ],
        out,
    )

    # 9. did pods flap between ready / not ready, or restart?
    flaps = per_pod(
        f'sum by (pod) (changes(kube_pod_status_ready{{{ns},condition="true"}}[{win}]))'
    )
    restarts = per_pod(
        f"sum by (pod) (increase(kube_pod_container_status_restarts_total{{{ns}}}[{win}]))"
    )
    table(
        "9. readiness changes and restarts per pod (a new pod changes once: not ready -> ready)",
        ["pod", "ready changes", "restarts"],
        [
            [p, f"{flaps.get(p, 0):.0f}", f"{restarts.get(p, 0):.0f}"]
            for p in sorted(set(flaps) | set(restarts))
        ],
        out,
    )

    # 10. how evenly did Nginx spread the work over the event-service pods?
    res = query(
        f"sum by (pod) (increase(http_server_requests_seconds_count{{{ns},"
        f'application="event-service",uri=~"/api/.*|/internal/.*"}}[{win}]))',
        t1,
    )
    total = sum(v for _, v in res) or 1
    table(
        "10. requests handled per event-service pod (load balancing; includes ~2000 warm-up requests per pod)",
        ["pod", "requests", "share"],
        [
            [m.get("pod", "?"), f"{v:.0f}", f"{v / total * 100:.0f}%"]
            for m, v in sorted(res, key=lambda x: -x[1])
        ],
        out,
    )

    # 11. the whole Docker VM (all kind nodes share it): CPU busy and free memory
    # node-exporter on every kind node sees the same VM, so we take one value.
    busy = 'max(1 - avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[1m])))'
    cpus = query('max(count by (instance) (node_cpu_seconds_total{mode="idle"}))', t1)
    vm_avg = query(f"avg_over_time(({busy})[{win}:15s])", t1)
    vm_peak = query(f"max_over_time(({busy})[{win}:15s])", t1)
    mem_total = query("max(node_memory_MemTotal_bytes)", t1)
    mem_min = query(
        f"min_over_time(max(node_memory_MemAvailable_bytes)[{win}:15s])", t1
    )
    n = cpus[0][1] if cpus else 0
    rows = []
    if vm_avg and vm_peak:
        rows.append(
            [
                "CPU busy",
                f"{vm_avg[0][1] * 100:.0f}% (~{vm_avg[0][1] * n:.1f} of {n:.0f} CPUs)",
                f"{vm_peak[0][1] * 100:.0f}% (~{vm_peak[0][1] * n:.1f} of {n:.0f} CPUs)",
            ]
        )
    if mem_total and mem_min:
        rows.append(
            [
                "memory free (lowest)",
                f"total {mem_total[0][1] / 2**30:.1f} GiB",
                f"{mem_min[0][1] / 2**30:.2f} GiB free",
            ]
        )
    table(
        "11. the whole Docker VM (all nodes, k6, monitoring and the app share it)",
        ["", "average", "worst moment"],
        rows,
        out,
    )

    with open(os.path.join(folder, "diagnose.txt"), "w") as f:
        f.write("\n".join(out) + "\n")
    print(f"\nSaved: {folder}/diagnose.txt")


if __name__ == "__main__":
    main()
