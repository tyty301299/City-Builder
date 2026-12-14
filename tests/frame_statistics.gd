class_name FrameStatistics
extends RefCounted
## Nearest-rank percentiles; keeps original samples for auditing the report.


static func summarize(samples_ms: Array[float]) -> Dictionary:
	if samples_ms.is_empty():
		return {}
	var sorted: Array[float] = samples_ms.duplicate()
	sorted.sort()
	var total: float = 0.0
	var over_budget: int = 0
	for duration: float in sorted:
		total += duration
		if duration > 1000.0 / 30.0:
			over_budget += 1
	return {"samples": sorted.size(), "mean_ms": total / sorted.size(),
		"p50_ms": sorted[ceili(sorted.size() * 0.50) - 1],
		"p95_ms": sorted[ceili(sorted.size() * 0.95) - 1],
		"p99_ms": sorted[ceili(sorted.size() * 0.99) - 1],
		"max_ms": sorted[-1], "over_33_33_ms": over_budget}
