"""Match iPhone background intervals to independent Godot recovery checks."""
import argparse
import csv
import json
from pathlib import Path

BACKGROUND = "UIApplicationDidEnterBackgroundNotification"
FOREGROUND = "UIApplicationWillEnterForegroundNotification"
LOCK = "UIApplicationProtectedDataWillBecomeUnavailable"
UNLOCK = "UIApplicationProtectedDataDidBecomeAvailable"
CHECKS = ("canceled", "input", "intact", "saved", "sim", "motion")


def analyze(events, native):
    if not events or events[0]["event"] != "open" or events[0].get("matches") is not True:
        raise ValueError("Missing or mismatched initial save")
    start = events[0]["unix"]
    timeline = [(float(r["unix"]), r["event"]) for r in native if float(r["unix"]) >= start]
    boundaries = [i for i, (_, name) in enumerate(timeline) if name == BACKGROUND]
    cycles = []
    pending = False
    for i, index in enumerate(boundaries):
        begin = timeline[index][0]
        stop = boundaries[i+1] if i+1 < len(boundaries) else len(timeline)
        end = timeline[stop][0] if stop < len(timeline) else float("inf")
        resumed = [t for t, name in timeline[index:stop] if name == FOREGROUND]
        if not resumed:
            pending = stop == len(timeline)
            continue
        previous = cycles[-1]["resume"] if cycles else start
        locked = any(previous <= t < resumed[0] and name == LOCK for t, name in timeline)
        unlocked = any(begin <= t < end and name == UNLOCK for t, name in timeline)
        previews = [r for r in events if previous <= r["unix"] < begin and r["event"] == "preview"]
        reports = [r for r in events if resumed[0] <= r["unix"] < end and r["event"] == "foreground"]
        errors = []
        if not previews or previews[-1].get("pending") is not True:
            errors.append("preview")
        if locked != unlocked:
            errors.append("protected_data")
        if len(reports) != 1 or len(resumed) != 1:
            errors.append("foreground_count")
        else:
            errors.extend(key for key in CHECKS if reports[0].get(key) is not True)
        cycles.append(dict(resume=resumed[0], locked=locked, seconds=round(resumed[0]-begin, 2),
                           errors=errors))
    passed = (all(not c["errors"] for c in cycles) and
              {c["locked"] for c in cycles} == {True, False} and
              len(cycles) == sum(r["event"] == "foreground" for r in events) and
              len(boundaries) == len(cycles) + int(pending))
    return dict(pid=events[0]["pid"], cycles=cycles, pending=pending, passed=passed)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("events", type=Path)
    parser.add_argument("native", type=Path)
    args = parser.parse_args()
    with args.native.open() as stream:
        result = analyze([json.loads(line) for line in args.events.read_text().splitlines()],
                         list(csv.DictReader(stream)))
    print(json.dumps(result, indent=2))
    raise SystemExit(0 if result["passed"] else 1)
