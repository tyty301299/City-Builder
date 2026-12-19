"""Summarize copied phone QA files without touching a device or a save."""
import argparse
import csv
import json
import math
from pathlib import Path
from statistics import median


def summarize(folder: Path) -> dict:
    rows = [json.loads(line) for line in (folder / "qa-frames.jsonl").read_text().splitlines()]
    result = {}
    for phase in ("menu", "city"):
        batches = [row for row in rows if row["phase"] == phase]
        times = sorted(value / 1000 for row in batches for value in row["frame_us"])
        if not times:
            continue
        result[phase] = {
            "frames": len(times), "seconds": sum(times) / 1000,
            "draws_per_second": 1000 * len(times) / sum(times),
            "median_ms": median(times), "p95_ms": times[math.ceil(.95 * len(times)) - 1],
            "p99_ms": times[math.ceil(.99 * len(times)) - 1],
            "over_30fps_budget": sum(t > 1000 / 30 for t in times),
            "touches": sum(row["touches"] for row in batches),
            "max_cells": max(row["cells"] for row in batches),
        }
    with (folder / "qa-memory.csv").open() as stream:
        memory = list(csv.DictReader(stream))
    sizes = [int(row["footprint_bytes"]) / 2**20 for row in memory if row["footprint_bytes"]]
    levels = {"0": "nominal", "1": "fair", "2": "serious", "3": "critical"}
    result["process"] = {
        "samples": len(memory), "peak_sampled_mib": max(sizes, default=None),
        "thermal_states": sorted({levels.get(row["thermal_state"], "unknown") for row in memory}),
    }
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    print(json.dumps(summarize(parser.parse_args().folder), indent=2))
