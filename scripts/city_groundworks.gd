class_name CityGroundworks
extends RefCounted
## Automatic earthworks for structures on sculpted land, in the Cities: Skylines way.
## A building levels its cell into a flat pad that eases into the land around it. A
## road stroke gets a smoothed, grade-limited height profile; each road cell becomes
## a bilinear patch so the land under it matches the road, and road cells over water
## become bridges whose deck heights live in `terrain.decks`. Samples pinned by built
## neighbours (or outside the owned plot) are never moved. Earthworks are free.
## On flat land nothing here changes a single height sample.

const PAD_SNAP: float = 0.05
## Largest step a new pad may leave against a built neighbour's shared edge.
const CLIFF: float = 0.6
## Largest height change from one road cell to the next.
const ROAD_GRADE: float = 0.45
const BRIDGE_CLEARANCE: float = 0.35
## Samples of easing around pads and roads (one cell).
const BLEND: int = 4
## A road cell whose land sags this far below its corners is a bridge even when dry.
const SAG: float = 0.15
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]


# --- Pads -------------------------------------------------------------------------

## Height a building stands on: the mean of the cell's own interior samples. Edge
## samples are shared with neighbours; the interior never is, so it is the pad itself.
static func pad_height(terrain: CityTerrain, cell: Vector2i) -> float:
	var rect: Rect2i = CityTerrain.cell_samples(cell)
	var total: float = 0.0
	for j: int in range(rect.position.y + 1, rect.end.y - 1):
		for i: int in range(rect.position.x + 1, rect.end.x - 1):
			total += terrain.sample(i, j)
	return total / float((rect.size.x - 2) * (rect.size.y - 2))


## Shared edge samples with each built side neighbour, as one flat list.
static func _built_edges(terrain: CityTerrain, cell: Vector2i, built: Dictionary) -> PackedFloat32Array:
	var rect: Rect2i = CityTerrain.cell_samples(cell)
	var values := PackedFloat32Array()
	for side: Vector2i in SIDES:
		# A bridge's edge is the canal bank below it, not something to line up with.
		if not built.has(cell + side) or terrain.decks.has(cell + side):
			continue
		for k: int in range(CityTerrain.RES + 1):
			var i: int = rect.end.x - 1 if side.x > 0 else rect.position.x if side.x < 0 else rect.position.x + k
			var j: int = rect.end.y - 1 if side.y > 0 else rect.position.y if side.y < 0 else rect.position.y + k
			values.append(terrain.sample(i, j))
	return values


## {height, error}: where a new pad on `cell` would sit, and why it cannot be built.
## A pad next to built neighbours takes their shared-edge height, so houses line up
## with the road they face; otherwise it takes the cell's mean height.
static func pad_plan(terrain: CityTerrain, cell: Vector2i, built: Dictionary) -> Dictionary:
	if terrain == null or not BuildRules.contains(cell):
		return {"height": 0.0, "error": ""}
	if terrain.is_water_cell(cell):
		return {"height": maxf(terrain.water_level, terrain.cell_height(cell)), "error": BuildRules.WATER_ERROR}
	var edges: PackedFloat32Array = _built_edges(terrain, cell, built)
	var height: float = terrain.cell_height(cell)
	if not edges.is_empty():
		var total: float = 0.0
		for value: float in edges:
			total += value
		height = total / edges.size()
	height = snappedf(height, PAD_SNAP)
	for value: float in edges:
		if absf(value - height) > CLIFF:
			return {"height": height, "error": BuildRules.CLIFF_ERROR}
	return {"height": height, "error": ""}


## Level `cell` into a flat pad at `height` and ease the unpinned ring around it.
## Returns true when any sample moved (never on flat land at the same height).
static func level_pad(terrain: CityTerrain, cell: Vector2i, height: float) -> bool:
	var rect: Rect2i = CityTerrain.cell_samples(cell)
	var heights: PackedFloat32Array = terrain.heights
	var moved: bool = false
	var side: int = CityTerrain.SIDE
	height = clampf(height, CityTerrain.MIN_HEIGHT, CityTerrain.MAX_HEIGHT)
	for j: int in range(maxi(rect.position.y, 0), mini(rect.end.y, side)):
		for i: int in range(maxi(rect.position.x, 0), mini(rect.end.x, side)):
			if terrain.is_pinned(i, j) or absf(heights[j * side + i] - height) < 0.0005:
				continue
			heights[j * side + i] = height
			moved = true
	var outer: Rect2i = rect.grow(BLEND).intersection(Rect2i(1, 1, side - 2, side - 2))
	for j: int in range(outer.position.y, outer.end.y):
		for i: int in range(outer.position.x, outer.end.x):
			if rect.has_point(Vector2i(i, j)) or terrain.is_pinned(i, j):
				continue
			var dx: int = maxi(maxi(rect.position.x - i, i - (rect.end.x - 1)), 0)
			var dy: int = maxi(maxi(rect.position.y - j, j - (rect.end.y - 1)), 0)
			var w: float = _falloff(maxi(dx, dy))
			var next: float = lerpf(heights[j * side + i], height, w)
			if absf(next - heights[j * side + i]) < 0.0005:
				continue
			heights[j * side + i] = next
			moved = true
	if moved:
		terrain.heights = heights
		terrain._upload(outer.merge(rect.intersection(Rect2i(0, 0, side, side))))
	return moved


static func _falloff(distance: int) -> float:
	var t: float = clampf(float(distance) / float(BLEND + 1), 0.0, 1.0)
	return 0.5 + 0.5 * cos(t * PI)


# --- Roads ------------------------------------------------------------------------

## Height a road cell is driven at: the deck on a bridge, else its patch centre.
static func road_center(terrain: CityTerrain, cell: Vector2i) -> float:
	if terrain.decks.has(cell):
		return float(terrain.decks[cell])
	var corners: PackedFloat32Array = terrain.cell_corners(cell)
	return (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25


## Sample index of the cell-corner vertex `v`, where vertex (a, b) is world (a-0.5, b-0.5).
static func vertex_sample(v: Vector2i) -> Vector2i:
	return Vector2i((v.x + 16) * CityTerrain.RES, (v.y + 16) * CityTerrain.RES)


## Corner vertices of a cell in cell_corners() order.
static func cell_vertices(cell: Vector2i) -> Array[Vector2i]:
	return [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]


## Highest deck among cells sharing vertex `v`, or NAN when none is a bridge.
static func vertex_deck(decks: Dictionary, v: Vector2i) -> float:
	var best: float = NAN
	if decks.is_empty():
		return best
	for offset: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var cell: Vector2i = v + offset
		if decks.has(cell):
			var deck: float = float(decks[cell])
			best = deck if is_nan(best) else maxf(best, deck)
	return best


## Corner heights a road cell is drawn with: flat at its deck on a bridge, otherwise
## the land corners, lifted to a neighbouring deck where it meets a bridge.
static func road_corners(terrain: CityTerrain, cell: Vector2i) -> PackedFloat32Array:
	if terrain.decks.has(cell):
		var deck: float = float(terrain.decks[cell])
		return PackedFloat32Array([deck, deck, deck, deck])
	var corners: PackedFloat32Array = terrain.cell_corners(cell)
	if terrain.decks.is_empty():
		return corners
	var vertices: Array[Vector2i] = cell_vertices(cell)
	for k: int in range(4):
		var deck: float = vertex_deck(terrain.decks, vertices[k])
		if not is_nan(deck):
			corners[k] = deck
	return corners


## Plan the earthworks for a road stroke without touching the land.
## `path` is the stroke in order; `roads` holds the road cells already built.
## Returns {cells, profile, bridges (cell -> deck), corners (cell -> 4 heights)}:
## `corners` covers every new land cell; bridge cells are drawn flat at their deck.
static func plan_road(terrain: CityTerrain, path: Array[Vector2i], roads: Dictionary) -> Dictionary:
	var cells: Array[Vector2i] = []
	var order: Dictionary = {}
	for cell: Vector2i in path:
		if not order.has(cell) and BuildRules.contains(cell):
			order[cell] = cells.size()
			cells.append(cell)
	var n: int = cells.size()
	var profile := PackedFloat32Array()
	profile.resize(n)
	var fixed: Array[bool] = []
	fixed.resize(n)
	var water: Array[bool] = []
	water.resize(n)
	for i: int in range(n):
		var cell: Vector2i = cells[i]
		fixed[i] = roads.has(cell)
		water[i] = not fixed[i] and terrain.is_water_cell(cell)
		profile[i] = road_center(terrain, cell) if fixed[i] else terrain.cell_height(cell)
	# Bridge runs: consecutive new water cells share one flat deck, high enough to
	# clear the water and the banks it spans, and level with any bridge it extends.
	var bridges: Dictionary = {}
	var i: int = 0
	while i < n:
		if not water[i]:
			i += 1
			continue
		var start: int = i
		while i < n and water[i]:
			i += 1
		var deck: float = terrain.water_level + BRIDGE_CLEARANCE
		for k: int in range(start, i):
			for corner: float in terrain.cell_corners(cells[k]):
				deck = maxf(deck, corner)
		for k: int in [start - 1, i]:
			if k >= 0 and k < n and fixed[k] and terrain.decks.has(cells[k]):
				deck = maxf(deck, float(terrain.decks[cells[k]]))
		deck = snappedf(deck, 0.01)
		for k: int in range(start, i):
			profile[k] = deck
			fixed[k] = true
			bridges[cells[k]] = deck
	# Smooth the natural line a little, then cut and fill to the grade limit.
	for _pass: int in range(2):
		var source: PackedFloat32Array = profile.duplicate()
		for k: int in range(n):
			if fixed[k]:
				continue
			var before: float = source[k - 1] if k > 0 else source[k]
			var after: float = source[k + 1] if k < n - 1 else source[k]
			profile[k] = (before + source[k] * 2.0 + after) * 0.25
	for _pass: int in range(n + 2):
		var moved: bool = false
		for k: int in range(1, n):
			if not fixed[k]:
				var clamped: float = clampf(profile[k], profile[k - 1] - ROAD_GRADE, profile[k - 1] + ROAD_GRADE)
				moved = moved or not is_equal_approx(clamped, profile[k])
				profile[k] = clamped
		for k: int in range(n - 2, -1, -1):
			if not fixed[k]:
				var clamped: float = clampf(profile[k], profile[k + 1] - ROAD_GRADE, profile[k + 1] + ROAD_GRADE)
				moved = moved or not is_equal_approx(clamped, profile[k])
				profile[k] = clamped
		if not moved:
			break
	# Corner heights. A vertex shared with built land keeps its height (no cracks, no
	# moved neighbours); one touching a bridge meets its deck; the rest average the
	# profile of the new road cells around it, so turns and crossings stay gentle.
	var all_decks: Dictionary = terrain.decks.duplicate()
	all_decks.merge(bridges, true)
	var vertex_cache: Dictionary = {}
	var corners: Dictionary = {}
	for k: int in range(n):
		var cell: Vector2i = cells[k]
		if roads.has(cell) or bridges.has(cell):
			continue
		var values := PackedFloat32Array()
		for v: Vector2i in cell_vertices(cell):
			if not vertex_cache.has(v):
				vertex_cache[v] = _vertex_height(terrain, v, all_decks, order, profile, roads)
			values.append(float(vertex_cache[v]))
		corners[cell] = values
	return {"cells": cells, "profile": profile, "bridges": bridges, "corners": corners}


static func _vertex_height(terrain: CityTerrain, v: Vector2i, decks: Dictionary, order: Dictionary, profile: PackedFloat32Array, roads: Dictionary) -> float:
	var deck: float = vertex_deck(decks, v)
	if not is_nan(deck):
		return deck
	var s: Vector2i = vertex_sample(v)
	if terrain.is_pinned(s.x, s.y):
		return terrain.sample(s.x, s.y)
	var total: float = 0.0
	var count: int = 0
	for offset: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var cell: Vector2i = v + offset
		if order.has(cell) and not roads.has(cell):
			total += profile[int(order[cell])]
			count += 1
	return total / count if count > 0 else terrain.sample(s.x, s.y)


## Cut and fill the land to a planned road: every new land cell becomes its bilinear
## patch and the land around eases into it. Bridges leave the water below untouched.
## Returns true when any sample moved.
static func shape_road(terrain: CityTerrain, plan: Dictionary) -> bool:
	var corners: Dictionary = plan.corners
	if corners.is_empty():
		return false
	var side: int = CityTerrain.SIDE
	var heights: PackedFloat32Array = terrain.heights
	var shaped: Dictionary = {}
	var protected: Dictionary = {}
	for cell: Vector2i in plan.bridges:
		var rect: Rect2i = CityTerrain.cell_samples(cell)
		for j: int in range(rect.position.y, rect.end.y):
			for i: int in range(rect.position.x, rect.end.x):
				protected[Vector2i(i, j)] = true
	for cell: Vector2i in terrain.decks:
		var rect: Rect2i = CityTerrain.cell_samples(cell)
		for j: int in range(rect.position.y, rect.end.y):
			for i: int in range(rect.position.x, rect.end.x):
				protected[Vector2i(i, j)] = true
	var moved: bool = false
	var bounds := Rect2i()
	for cell: Vector2i in corners:
		var c: PackedFloat32Array = corners[cell]
		var rect: Rect2i = CityTerrain.cell_samples(cell)
		bounds = rect if bounds.has_area() == false else bounds.merge(rect)
		for j: int in range(maxi(rect.position.y, 0), mini(rect.end.y, side)):
			var fv: float = float(j - rect.position.y) / CityTerrain.RES
			for i: int in range(maxi(rect.position.x, 0), mini(rect.end.x, side)):
				shaped[Vector2i(i, j)] = true
				if terrain.is_pinned(i, j):
					continue
				var fu: float = float(i - rect.position.x) / CityTerrain.RES
				var h: float = clampf(lerpf(lerpf(c[0], c[1], fu), lerpf(c[2], c[3], fu), fv), CityTerrain.MIN_HEIGHT, CityTerrain.MAX_HEIGHT)
				if absf(heights[j * side + i] - h) >= 0.0005:
					heights[j * side + i] = h
					moved = true
	# Embankments and cuttings: each free sample near the road eases toward the
	# nearest road edge, fully at the edge and not at all one cell away.
	var nearest: Dictionary = {}
	for cell: Vector2i in corners:
		var c: PackedFloat32Array = corners[cell]
		var rect: Rect2i = CityTerrain.cell_samples(cell)
		var outer: Rect2i = rect.grow(BLEND).intersection(Rect2i(1, 1, side - 2, side - 2))
		bounds = bounds.merge(outer)
		for j: int in range(outer.position.y, outer.end.y):
			for i: int in range(outer.position.x, outer.end.x):
				var key := Vector2i(i, j)
				if shaped.has(key) or protected.has(key) or terrain.is_pinned(i, j):
					continue
				var dx: int = maxi(maxi(rect.position.x - i, i - (rect.end.x - 1)), 0)
				var dy: int = maxi(maxi(rect.position.y - j, j - (rect.end.y - 1)), 0)
				var distance: int = maxi(dx, dy)
				if nearest.has(key) and int(nearest[key].x) <= distance:
					continue
				var fu: float = clampf(float(i - rect.position.x) / CityTerrain.RES, 0.0, 1.0)
				var fv: float = clampf(float(j - rect.position.y) / CityTerrain.RES, 0.0, 1.0)
				nearest[key] = Vector2(distance, lerpf(lerpf(c[0], c[1], fu), lerpf(c[2], c[3], fu), fv))
	for key: Vector2i in nearest:
		var entry: Vector2 = nearest[key]
		var k: int = key.y * side + key.x
		var next: float = lerpf(heights[k], entry.y, _falloff(int(entry.x)))
		if absf(next - heights[k]) >= 0.0005:
			heights[k] = next
			moved = true
	if moved:
		terrain.heights = heights
		terrain._upload(bounds)
	return moved


# --- Bridges ----------------------------------------------------------------------

static func is_bridge(terrain: CityTerrain, cell: Vector2i) -> bool:
	if terrain.is_water_cell(cell):
		return true
	var corners: PackedFloat32Array = terrain.cell_corners(cell)
	var low: float = minf(minf(corners[0], corners[1]), minf(corners[2], corners[3]))
	return terrain.cell_range(cell).x < low - SAG


## Recompute every bridge deck from the land: connected bridge cells share one deck,
## clear of the water and level with the highest corner they span (the abutments a
## road commit raised). Returns true when `terrain.decks` changed.
static func refresh_decks(terrain: CityTerrain, roads: Array[Vector2i]) -> bool:
	var bridges: Dictionary = {}
	for cell: Vector2i in roads:
		if is_bridge(terrain, cell):
			bridges[cell] = true
	var decks: Dictionary = {}
	for start: Vector2i in bridges:
		if decks.has(start):
			continue
		var run: Array[Vector2i] = [start]
		var seen: Dictionary = {start: true}
		var k: int = 0
		var deck: float = terrain.water_level + BRIDGE_CLEARANCE
		while k < run.size():
			var cell: Vector2i = run[k]
			k += 1
			for corner: float in terrain.cell_corners(cell):
				deck = maxf(deck, corner)
			for side: Vector2i in SIDES:
				var next: Vector2i = cell + side
				if bridges.has(next) and not seen.has(next):
					seen[next] = true
					run.append(next)
		deck = snappedf(deck, 0.01)
		for cell: Vector2i in run:
			decks[cell] = deck
	if decks == terrain.decks:
		return false
	terrain.decks = decks
	return true


# --- Ghosts -----------------------------------------------------------------------

## A rigid tile tilted to the plane through four corner heights (shear keeps posts
## upright, like the deformed road), lifted so no corner sinks below `floor_corners`.
static func tile_transform(cell: Vector2i, corners: PackedFloat32Array, rotation: Basis, lift: float = 0.0, floor_corners: PackedFloat32Array = PackedFloat32Array()) -> Transform3D:
	var center: float = (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
	var sx: float = ((corners[1] + corners[3]) - (corners[0] + corners[2])) * 0.5
	var sz: float = ((corners[2] + corners[3]) - (corners[0] + corners[1])) * 0.5
	var raise: float = 0.0
	if floor_corners.size() == 4:
		for k: int in range(4):
			raise = maxf(raise, floor_corners[k] - corners[k])
	var shear := Basis(Vector3(1.0, sx, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, sz, 1.0))
	return Transform3D(shear * rotation, Vector3(cell.x, center + raise + lift, cell.y))
