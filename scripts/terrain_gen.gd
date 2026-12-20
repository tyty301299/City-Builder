class_name TerrainGen
extends RefCounted
## Natural land for new Campaign and Sandbox cities. Deterministic for a given seed.
##
## - The start area around the entrance road and the first 16 x 16 plot stay gentle,
##   so the opening plays exactly as on flat land.
## - Outside that plot: low rolling swells, a wooded-looking hill near the far (north)
##   edge and a small pond in the south-east corner, owned only after expanding.
## - Heights stay within about 2.5 m and ease back to 0 at the land border so the land
##   meets the countryside.

const DEFAULT_SEED: int = 20261220
## Distance from the entrance road (cells -1..1 on row 0) that stays exactly flat.
const START_RADIUS: float = 6.0
## Chebyshev half-size of the first owned plot around its centre (-0.5, -0.5).
const FIRST_PLOT_HALF: float = 8.0
const PEAK: float = 1.9
## The hill band spans z in [-16.5, -8.5]: from the land border to the first plot.
const HILL_HALF_WIDTH: float = 4.0
const POND_DEPTH: float = 0.95


static func generate(seed: int = DEFAULT_SEED) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var phase_a: float = rng.randf_range(0.0, TAU)
	var phase_b: float = rng.randf_range(0.0, TAU)
	var phase_c: float = rng.randf_range(0.0, TAU)
	var wave_a: float = rng.randf_range(0.42, 0.55)
	var wave_b: float = rng.randf_range(0.36, 0.48)
	var hill := Vector2(rng.randf_range(-5.0, 1.0), -12.5)
	var hill_spread: float = rng.randf_range(7.5, 9.5)
	var pond := Vector2(rng.randf_range(10.0, 11.0), rng.randf_range(10.0, 11.0))
	var pond_radius: float = rng.randf_range(2.6, 3.1)
	var heights := PackedFloat32Array()
	heights.resize(CityTerrain.SIDE * CityTerrain.SIDE)
	for j: int in range(CityTerrain.SIDE):
		var z: float = CityTerrain.ORIGIN.y + float(j) / CityTerrain.RES
		for i: int in range(CityTerrain.SIDE):
			var x: float = CityTerrain.ORIGIN.x + float(i) / CityTerrain.RES
			heights[j * CityTerrain.SIDE + i] = _height(x, z, phase_a, phase_b, phase_c, wave_a, wave_b, hill, hill_spread, pond, pond_radius)
	return heights


static func _height(x: float, z: float, phase_a: float, phase_b: float, phase_c: float, wave_a: float, wave_b: float,
		hill: Vector2, hill_spread: float, pond: Vector2, pond_radius: float) -> float:
	var ring: float = maxf(absf(x + 0.5), absf(z + 0.5))
	# 1 inside the land, easing to 0 over the last 4 m so the border stays at 0.
	var border: float = smoothstep(0.0, 4.0, 16.0 - ring)
	# Outer land rises from the first plot's edge; the plot itself only gets soft swells.
	var outer: float = smoothstep(FIRST_PLOT_HALF - 0.5, FIRST_PLOT_HALF + 2.5, ring)
	var start: float = smoothstep(START_RADIUS, START_RADIUS + 2.0, _start_distance(x, z))
	# Only positive swells, so no accidental puddles under the default water level.
	var swell: float = 0.5 + 0.3 * sin(x * wave_a + phase_a) * cos(z * wave_b + phase_b) + 0.2 * sin((x - z) * 0.31 + phase_c)
	var rolling: float = swell * lerpf(0.12, 0.55, outer)
	# The edge hill: a soft cosine bump across the band between the first plot and the
	# border, so it reaches 0 on both sides by itself and never gets steep.
	var ridge: float = 0.0
	var along: float = (x - hill.x) / hill_spread
	var across: float = (z - hill.y) / HILL_HALF_WIDTH
	if absf(along) < 1.0 and absf(across) < 1.0:
		ridge = PEAK * (0.5 + 0.5 * cos(along * PI)) * (0.5 + 0.5 * cos(across * PI))
	var h: float = rolling * start * border + ridge
	var to_pond: float = Vector2(x, z).distance_to(pond)
	if to_pond < pond_radius + 1.6:
		var bowl: float = -POND_DEPTH * (1.0 - smoothstep(0.0, pond_radius, to_pond))
		h = lerpf(h, bowl, 1.0 - smoothstep(pond_radius, pond_radius + 1.6, to_pond))
	return clampf(h, -POND_DEPTH, 2.5)


## Distance from the entrance road segment x in [-1, 1], z = 0.
static func _start_distance(x: float, z: float) -> float:
	return Vector2(x - clampf(x, -1.0, 1.0), z).length()
