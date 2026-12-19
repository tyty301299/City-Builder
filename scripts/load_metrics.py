"""Summarize a continuous physical-device load run from copied QA files."""
import argparse
from collections import Counter
import csv
import json
import math
from pathlib import Path
from statistics import median

LEVELS = {"0": "nominal", "1": "fair", "2": "serious", "3": "critical"}


def window(intervals, samples):
    ordered = sorted(intervals)
    sizes = [int(row["footprint_bytes"]) / 2**20 for row in samples if row["footprint_bytes"]]
    return {
        "intervals": len(ordered),
        "seconds": sum(ordered) / 1e6,
        "draws_per_second": len(ordered) * 1e6 / sum(ordered) if ordered else None,
        "p95_ms": ordered[math.ceil(.95 * len(ordered)) - 1] / 1000 if ordered else None,
        "p99_ms": ordered[math.ceil(.99 * len(ordered)) - 1] / 1000 if ordered else None,
        "max_ms": max(ordered) / 1000 if ordered else None,
        "over_30fps_budget": sum(t > 1e6 / 30 for t in ordered),
        "memory_samples": len(sizes),
        "median_mib": median(sizes) if sizes else None,
        "peak_mib": max(sizes, default=None),
        "thermal": dict(Counter(LEVELS.get(row["thermal_state"], "unknown") for row in samples)),
    }


def analyze(events, samples):
    opened = events[0]
    if opened["event"] != "open":
        raise ValueError("Expected session header")
    # A focus interruption invalidates earlier time, even when the process survives.
    done = next((i for i, row in enumerate(events) if row["event"] == "done"), None)
    run = events[:done + 1] if done is not None else events
    restarts = [i for i, row in enumerate(run) if row["event"] == "return"]
    if restarts:
        run = run[restarts[-1]+1:]
    batches = [r for r in run if r["event"] == "frames"]
    if not batches:
        raise ValueError("No frame batch yet")
    intervals = [v for batch in batches for v in batch["frame_us"]]
    if min(intervals) <= 0 or sum(intervals) != batches[-1]["us"]:
        raise ValueError("Missing or invalid frame intervals")
    start = batches[0]["unix"] - batches[0]["us"] / 1e6
    end = batches[-1]["unix"]
    times = [r for r in samples if start <= float(r["unix_seconds"]) <= end]
    checkpoints = [r for r in run if r["event"] == "save"]
    saves = [r["ok"] for r in checkpoints]
    timings = [r for r in checkpoints if "dispatch_us" in r and "total_us" in r]
    stalls = [r for r in run if r["event"] == "stall"]
    # A suspended main loop may receive no Godot focus callback. Reject the run
    # when both the render and 2-second sampling clocks have a prolonged gap.
    sample_times = [start] + [float(r["unix_seconds"]) for r in times] + [end]
    max_gap = max(b - a for a, b in zip(sample_times, sample_times[1:]))
    continuous = max(intervals) < 5_000_000 and max_gap < 6 and not any(
        r["event"] in ("pause", "focus_out") for r in run)
    complete = done is not None and sum(intervals) >= 1200_000_000 and continuous
    result = {
        "fixture": opened, "restarts": len(restarts), "complete": complete,
        "uninterrupted": continuous, "max_sample_gap_seconds": max_gap,
        "load_maintained": all(r["sim"] and r["motion"] and r["cars"] == 6 and
                               r["walkers"] == 12 and r["population"] == 200 for r in batches),
        "zoom_range": [min(r["zoom"] for r in batches), max(r["zoom"] for r in batches)],
        "saves_ok": sum(saves), "saves_failed": saves.count(False),
        "checkpoint_timing": {
            "count": len(timings),
            "dispatch_median_ms": median(r["dispatch_us"] for r in timings) / 1000 if timings else None,
            "dispatch_max_ms": max(r["dispatch_us"] for r in timings) / 1000 if timings else None,
            "completion_max_ms": max(r["total_us"] for r in timings) / 1000 if timings else None,
        },
        "over_80_ms": sum(t > 80_000 for t in intervals),
        "over_1_second": sum(t > 1_000_000 for t in intervals),
        "stalls_logged": len(stalls),
        "stalls_with_writer": sum(r["saving"] for r in stalls),
        "worst_stall": max(stalls, key=lambda r: r["gap_us"], default=None),
        "final_save_matches": run[-1]["matches"] and run[-1]["saved"] if complete else None,
        "overall": window(intervals, times),
        "minutes": [],
    }
    elapsed = 0
    buckets = [[] for _ in range(sum(intervals) // 60_000_000)]
    for v in intervals:
        index = elapsed // 60_000_000
        if index < len(buckets):
            buckets[index].append(v)
        elapsed += v
    for i, bucket in enumerate(buckets):
        left = start + i * 60
        result["minutes"].append(window(bucket, [r for r in times if left <= float(r["unix_seconds"]) < left + 60]))
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path)
    parser.add_argument("memory", type=Path)
    args = parser.parse_args()
    events = [json.loads(line) for line in args.frames.read_text().splitlines()]
    with args.memory.open() as stream:
        print(json.dumps(analyze(events, list(csv.DictReader(stream))), indent=2))
