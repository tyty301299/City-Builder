class_name CityLakeLife
extends Node3D
## Life on the lakes the player digs: water lily pads and flowers in the shallows,
## a family of ducks paddling round larger ponds and a little rowboat on big lakes.
## Purely visual and bounded: two MultiMeshes for the lilies, one for the ducks and at
## most two boat nodes. Spawned deterministically from the height field, and only
## re-spawned a moment after the land stops changing (never per brush frame).
## Ducks and boats re-check the water under them every frame they move, so they never
## sit on land while a lake is being filled.

const DEBOUNCE: float = 0.4
const MAX_PADS: int = 120
const MAX_FLOWERS: int = 36
const MAX_DUCKS: int = 9
const MAX_BOATS: int = 2
## Lilies grow where the water is this deep (metres below the water level).
const LILY_DEPTH := Vector2(0.05, 0.5)
## A cell is open water when every probe in it is at least this far under.
const OPEN_DEPTH: float = 0.05
const DUCK_SPEED: float = 0.12
const BOAT_SPEED: float = 0.07
const BOAT_SCALE: float = 1.0
const MATERIAL: Shader = preload("res://sprites/scenery.gdshader")

var terrain: CityTerrain:
	set(value):
		if terrain == value:
			return
		if terrain != null and terrain.changed.is_connected(_on_terrain_changed):
			terrain.changed.disconnect(_on_terrain_changed)
		terrain = value
		if terrain != null:
			terrain.changed.connect(_on_terrain_changed)
		rebuild()
var active: bool = false
var reduced_motion: bool = false
var rebuild_count: int = 0
## Paddlers: {centre: Vector2, radius, phase, speed, scale, kind ("duck"/"boat"), index, color}.
var paddlers: Array[Dictionary] = []
## Where the shown lily pads float (kept for checks: MultiMesh data is GPU-side).
var pad_spots := PackedVector3Array()
var _pads := MultiMeshInstance3D.new()
var _flowers := MultiMeshInstance3D.new()
var _ducks := MultiMeshInstance3D.new()
var _boats: Array[MeshInstance3D] = []
var _rebuild_in: float = -1.0
var _time: float = 0.0
static var _material: ShaderMaterial
static var _meshes: Dictionary = {}


func _init() -> void:
	name = "LakeLife"
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = MATERIAL
	if _meshes.is_empty():
		_meshes = {"pad": _pad_mesh(), "flower": _flower_mesh(), "duck": _duck_mesh(), "boat": _rowboat_mesh()}
	for batch: MultiMeshInstance3D in [_pads, _flowers, _ducks]:
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.use_colors = true
		batch.material_override = _material
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
	_pads.name = "LilyPads"
	_pads.multimesh.mesh = _meshes.pad
	_flowers.name = "LilyFlowers"
	_flowers.multimesh.mesh = _meshes.flower
	_ducks.name = "Ducks"
	_ducks.multimesh.mesh = _meshes.duck
	for i: int in range(MAX_BOATS):
		var boat := MeshInstance3D.new()
		boat.name = "Boat%d" % i
		boat.mesh = _meshes.boat
		boat.material_override = _material
		boat.scale = Vector3.ONE * BOAT_SCALE
		boat.visible = false
		add_child(boat)
		_boats.append(boat)


func _on_terrain_changed(_rect: Rect2i) -> void:
	# Every brush frame pushes the rebuild back; it runs once the land has settled.
	_rebuild_in = DEBOUNCE


func pending() -> bool:
	return _rebuild_in >= 0.0


## Run a waiting rebuild now (tests, captures).
func flush() -> void:
	if pending():
		rebuild()


func _process(delta: float) -> void:
	if _rebuild_in >= 0.0:
		_rebuild_in -= delta
		if _rebuild_in < 0.0:
			rebuild()
	if active and not reduced_motion and not paddlers.is_empty():
		_time += minf(delta, 0.25)
		_place_paddlers()


func water_y() -> float:
	return (terrain.water_level if terrain != null else CityTerrain.DEFAULT_WATER) + CityTerrain.BASE


## Depth of water at a point (negative on dry land).
func depth_at(x: float, z: float) -> float:
	if terrain == null or not CityTerrain.contains_world(x, z):
		return -1.0
	return terrain.water_level - terrain.height_at(x, z)


func rebuild() -> void:
	_rebuild_in = -1.0
	rebuild_count += 1
	paddlers.clear()
	var pads: Array[Transform3D] = []
	var pad_colors: Array[Color] = []
	var flowers: Array[Transform3D] = []
	var open: Dictionary = {}
	if terrain != null:
		_scan(pads, pad_colors, flowers, open)
		_plan_paddlers(open)
	pad_spots = _fill(_pads.multimesh, pads, pad_colors, MAX_PADS)
	var flower_colors: Array[Color] = []
	for i: int in range(flowers.size()):
		flower_colors.append(Color.WHITE if i % 3 else Color(1.0, 0.86, 0.9))
	_fill(_flowers.multimesh, flowers, flower_colors, MAX_FLOWERS)
	_ducks.multimesh.instance_count = paddlers.filter(func(p: Dictionary) -> bool: return p.kind == "duck").size()
	_place_paddlers()


## One pass over every other height sample (0.5 m grid, which includes each cell's
## corners, edge middles and centre): lily spots in the shallows and open-water cells.
func _scan(pads: Array[Transform3D], pad_colors: Array[Color], flowers: Array[Transform3D], open: Dictionary) -> void:
	var level: float = terrain.water_level
	var surface: float = water_y() + 0.006
	var heights: PackedFloat32Array = terrain.heights
	var side: int = CityTerrain.SIDE
	var wet := {}
	for j: int in range(0, side, 2):
		for i: int in range(0, side, 2):
			var depth: float = level - heights[j * side + i]
			if depth <= 0.0:
				continue
			wet[Vector2i(i, j)] = depth
			if depth < LILY_DEPTH.x or depth > LILY_DEPTH.y + 0.1 or i == 0 or j == 0:
				continue
			# Lilies grow in clumps: a coarse 2 m patch decides, then each spot.
			if _hash(i >> 3, j >> 3, 11) > 0.78 or _hash(i, j, 3) > 0.85:
				continue
			var x: float = CityTerrain.ORIGIN.x + float(i) / CityTerrain.RES + (_hash(i, j, 5) - 0.5) * 0.36
			var z: float = CityTerrain.ORIGIN.y + float(j) / CityTerrain.RES + (_hash(i, j, 7) - 0.5) * 0.36
			var here: float = depth_at(x, z)
			if here < LILY_DEPTH.x or here > LILY_DEPTH.y or terrain.decks.has(Vector2i(roundi(x), roundi(z))):
				continue
			var size: float = 0.75 + 0.5 * _hash(i, j, 13)
			var basis := Basis(Vector3.UP, _hash(i, j, 17) * TAU).scaled(Vector3(size, 1.0, size))
			pads.append(Transform3D(basis, Vector3(x, surface, z)))
			pad_colors.append(Color(1.0, 1.0, 1.0).lerp(Color(0.82, 0.95, 0.7), _hash(i, j, 19)))
			if _hash(i, j, 23) < 0.3:
				var bloom := Vector3(x + 0.05 * size, surface, z - 0.03 * size)
				flowers.append(Transform3D(Basis(Vector3.UP, _hash(i, j, 29) * TAU).scaled(Vector3.ONE * (0.8 + 0.4 * _hash(i, j, 31))), bloom))
	# Open water: all nine probes of a cell (corners, edge middles, centre) are under.
	for cz: int in range(-16, 16):
		for cx: int in range(-16, 16):
			var i0: int = (cx + 16) * CityTerrain.RES
			var j0: int = (cz + 16) * CityTerrain.RES
			var shallowest: float = INF
			for dj: int in [0, 2, 4]:
				for di: int in [0, 2, 4]:
					shallowest = minf(shallowest, float(wet.get(Vector2i(i0 + di, j0 + dj), -1.0)))
			if shallowest >= OPEN_DEPTH:
				open[Vector2i(cx, cz)] = shallowest


## Ponds are connected open-water cells. Each pond of four cells or more gets a duck
## family on a circle that stays inside open water; big ponds also get a boat.
func _plan_paddlers(open: Dictionary) -> void:
	var seen := {}
	var ponds: Array[Array] = []
	var keys: Array = open.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y if a.y != b.y else a.x < b.x)
	for start: Vector2i in keys:
		if seen.has(start):
			continue
		var pond: Array[Vector2i] = []
		var queue: Array[Vector2i] = [start]
		seen[start] = true
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			pond.append(cell)
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
				var next: Vector2i = cell + step
				if open.has(next) and not seen.has(next):
					seen[next] = true
					queue.append(next)
		ponds.append(pond)
	# Biggest ponds first, so the bounded ducks and boats go where they read best.
	ponds.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size() if a.size() != b.size() else (a[0] as Vector2i) < (b[0] as Vector2i))
	var ducks: int = 0
	var boats: int = 0
	for pond: Array in ponds:
		if pond.size() < 4:
			break
		# The cell farthest from any shore (Chebyshev rings) is the pond's middle.
		var middle: Vector2i = pond[0]
		var reach: int = 0
		for cell: Vector2i in pond:
			var d: int = _shore_distance(cell, open)
			if d > reach or (d == reach and Vector2(cell).length_squared() < Vector2(middle).length_squared()):
				reach = d
				middle = cell
		# Everything within reach - 0.5 of the middle's centre is open water.
		var room: float = float(reach) - 0.5
		var seed_value: int = absi(middle.x * 31 + middle.y * 17)
		if boats < MAX_BOATS and room >= 2.2:
			paddlers.append({"kind": "boat", "index": boats, "centre": Vector2(middle), "radius": room - 0.85,
				"phase": _hash(middle.x, middle.y, 41) * TAU, "speed": BOAT_SPEED, "scale": BOAT_SCALE, "color": Color.WHITE})
			boats += 1
		var family: int = mini(1 + mini(pond.size() / 6, 3), MAX_DUCKS - ducks)
		if family <= 0:
			continue
		var radius: float = clampf(room - 0.25, 0.22, 1.1)
		if room >= 2.2:
			radius = minf(radius, 0.6)
		var direction: float = 1.0 if seed_value % 2 == 0 else -1.0
		var start_angle: float = _hash(middle.x, middle.y, 43) * TAU
		for k: int in range(family):
			# Mother leads; ducklings trail a body length apart on the same circle.
			paddlers.append({"kind": "duck", "index": ducks, "centre": Vector2(middle), "radius": radius,
				"phase": start_angle - direction * k * 0.2 / radius, "speed": DUCK_SPEED * direction, "scale": 1.3 if k == 0 else 0.85,
				"color": Color.WHITE if k == 0 else Color(1.0, 0.9, 0.55)})
			ducks += 1


func _shore_distance(cell: Vector2i, open: Dictionary) -> int:
	for ring: int in range(1, 5):
		for dz: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) == ring and not open.has(cell + Vector2i(dx, dz)):
					return ring
	return 5


func _place_paddlers() -> void:
	var surface: float = water_y()
	var duck_index: int = 0
	for boat: MeshInstance3D in _boats:
		boat.visible = false
	for paddler: Dictionary in paddlers:
		var radius: float = paddler.radius
		var angle: float = float(paddler.phase) + _time * float(paddler.speed) / radius
		var centre: Vector2 = paddler.centre
		var wobble: float = 1.0 + 0.06 * sin(_time * 0.7 + float(paddler.phase) * 3.0)
		var spot := Vector2(centre.x + cos(angle) * radius * wobble, centre.y + sin(angle) * radius * wobble)
		var forward := Vector2(-sin(angle), cos(angle)) * signf(float(paddler.speed))
		var heading: float = atan2(forward.x, forward.y)
		# Land rose under it mid-stroke: hide until the next rebuild moves it.
		var afloat: bool = depth_at(spot.x, spot.y) > 0.03
		if paddler.kind == "boat":
			var boat: MeshInstance3D = _boats[int(paddler.index)]
			boat.visible = afloat
			var rock: float = sin(_time * 1.3 + float(paddler.phase)) * 0.035
			# The rowboat's bow is -Z.
			boat.transform = Transform3D(Basis.from_euler(Vector3(0.0, heading + PI, rock)).scaled(Vector3.ONE * BOAT_SCALE), Vector3(spot.x, surface - 0.03, spot.y))
		else:
			var size: float = float(paddler.scale) if afloat else 0.0
			# The duck model faces -Z; turn it to the direction it paddles.
			var basis := Basis(Vector3.UP, heading + PI).scaled(Vector3.ONE * maxf(size, 0.0001))
			var bob: float = sin(_time * 2.4 + float(paddler.index) * 1.7) * 0.006
			_ducks.multimesh.set_instance_transform(duck_index, Transform3D(basis, Vector3(spot.x, surface - 0.035 * size + bob, spot.y)))
			_ducks.multimesh.set_instance_color(duck_index, paddler.color)
			paddler.afloat = afloat
			paddler.at = Vector3(spot.x, surface, spot.y)
			duck_index += 1


static func _fill(multimesh: MultiMesh, transforms: Array[Transform3D], colors: Array[Color], limit: int) -> PackedVector3Array:
	# Over the limit, keep an even spread across the whole land, not the first rows.
	var count: int = mini(transforms.size(), limit)
	var spots := PackedVector3Array()
	multimesh.instance_count = count
	for k: int in range(count):
		var pick: int = k * transforms.size() / count
		multimesh.set_instance_transform(k, transforms[pick])
		multimesh.set_instance_color(k, colors[pick])
		spots.append(transforms[pick].origin)
	return spots


static func _hash(a: int, b: int, salt: int) -> float:
	var h: int = (a * 374761393 + b * 668265263 + salt * 2246822519) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0


# --- Low-poly models (SceneryMesh: flat-shaded, colours baked in UVs) -------------------

## Round lily pad with its notch; tinted per instance.
static func _pad_mesh() -> ArrayMesh:
	var m := SceneryMesh.new()
	m.pivot(Vector3(0, -1, 0))
	var sides: int = 10
	var radius: float = 0.13
	for k: int in range(sides):
		if k == 0:
			continue
		var a0: float = TAU * float(k) / sides
		var a1: float = TAU * float(k + 1) / sides
		var color := Color("5e9e46") if k % 2 else Color("6aab4f")
		m.triangle(Vector3(0, 0.004, 0), Vector3(cos(a0) * radius, 0.0, sin(a0) * radius), Vector3(cos(a1) * radius, 0.0, sin(a1) * radius), color, 1.0)
	return m.commit()


## Water lily flower: two rings of cupped pink petals round a yellow heart.
static func _flower_mesh() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.cylinder(t, Vector3.ZERO, 0.012, 0.01, 0.03, 4, Color("4f8a3c"))
	for ring: int in range(2):
		var petals: int = 6 if ring == 0 else 5
		var lean: float = 0.75 if ring == 0 else 0.35
		var length: float = 0.075 if ring == 0 else 0.065
		for k: int in range(petals):
			var angle: float = TAU * (float(k) + 0.5 * ring) / petals
			var out := Vector3(cos(angle), 0.0, sin(angle))
			var across := Vector3(-out.z, 0.0, out.x)
			var base := Vector3(0, 0.03, 0) + out * 0.012
			var tip: Vector3 = base + (out * sin(lean) + Vector3.UP * cos(lean)) * length
			var mid: Vector3 = base + (out * sin(lean) + Vector3.UP * cos(lean)) * length * 0.5
			m.pivot(Vector3(0, 0.03, 0) - out * 0.03)
			var pink := Color("f39ab4") if ring == 0 else Color("f7b8c9")
			m.triangle(base, mid + across * 0.022, tip, pink, 1.0)
			m.triangle(base, tip, mid - across * 0.022, pink.lightened(0.12), 1.0)
	m.pivot(Vector3(0, 0.0, 0))
	m.blob(t, Vector3(0, 0.05, 0), Vector3(0.016, 0.012, 0.016), Color("f2cf55"))
	return m.commit()


## Small paddling duck, facing -Z; the body takes the instance colour.
static func _duck_mesh() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.blob(t, Vector3(0, 0.035, 0), Vector3(0.042, 0.03, 0.065), Color("f7f4ec"), 1.0, false, 1)
	m.blob(t, Vector3(0, 0.035, 0.05), Vector3(0.02, 0.022, 0.03), Color("f7f4ec"), 1.0, false, 3)
	m.blob(t, Vector3(0, 0.082, -0.045), Vector3(0.024, 0.026, 0.024), Color("f7f4ec"), 1.0, false, 2)
	m.box(t, Vector3(0, 0.078, -0.074), Vector3(0.016, 0.009, 0.024), Color("e8a33a"))
	return m.commit()


## Small painted rowboat (about 0.9 m), bow to -Z: white hull with a blue stripe,
## a timber floor and thwart, a rower in a light jacket and two oars.
static func _rowboat_mesh() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var length: float = 0.9
	var beam: float = 0.2
	var segments: int = 7
	var hull := Color("f4f1ea")
	var stripe := Color("3f6f9f")
	var wood := Color("c99a63")
	var rails: Array[Vector3] = []
	var keels: Array[Vector3] = []
	for i: int in range(segments + 1):
		# 0 at the square stern (+Z), 1 at the pointed bow (-Z).
		var f: float = float(i) / segments
		var half: float = beam * maxf(0.8 + 0.5 * f - 1.3 * f * f, 0.0)
		var z: float = length * 0.5 - length * f
		rails.append(Vector3(half, 0.1 + 0.05 * f * f * f, z))
		keels.append(Vector3(half * 0.55, -0.03, z))
	for side: float in [-1.0, 1.0]:
		var flip := Vector3(side, 1.0, 1.0)
		for i: int in range(segments):
			var r0: Vector3 = rails[i] * flip
			var r1: Vector3 = rails[i + 1] * flip
			var k0: Vector3 = keels[i] * flip
			var k1: Vector3 = keels[i + 1] * flip
			var s0: Vector3 = r0.lerp(k0, 0.3)
			var s1: Vector3 = r1.lerp(k1, 0.3)
			m.pivot(Vector3(0, 0.04, (r0.z + r1.z) * 0.5))
			m.quad(r0, r1, s1, s0, stripe)
			m.quad(s0, s1, k1, k0, hull)
			# The inside of the planking, seen from above.
			m.pivot(Vector3(side * 2.0, 0.04, (r0.z + r1.z) * 0.5))
			m.quad(r0, r1, s1, s0, hull.darkened(0.08))
	# Square stern board, the keel bottom and the floor boards.
	m.pivot(Vector3(0, 0.04, 0))
	m.quad(rails[0], rails[0] * Vector3(-1, 1, 1), keels[0] * Vector3(-1, 1, 1), keels[0], hull)
	for i: int in range(segments):
		m.quad(keels[i], keels[i + 1], keels[i + 1] * Vector3(-1, 1, 1), keels[i] * Vector3(-1, 1, 1), hull.darkened(0.2))
	m.pivot(Vector3(0, -1, 0))
	for i: int in range(segments - 1):
		var a: Vector3 = rails[i].lerp(keels[i], 0.7)
		var b: Vector3 = rails[i + 1].lerp(keels[i + 1], 0.7)
		m.quad(Vector3(a.x, 0.01, a.z), Vector3(b.x, 0.01, b.z), Vector3(-b.x, 0.01, b.z), Vector3(-a.x, 0.01, a.z), wood)
	m.box(t, Vector3(0, 0.07, 0.04), Vector3(beam * 1.6, 0.02, 0.07), wood.darkened(0.1))
	m.box(t, Vector3(0, 0.07, 0.36), Vector3(beam * 1.4, 0.02, 0.06), wood.darkened(0.1))
	# Rower on the thwart, facing the stern as rowers do.
	m.cylinder(t, Vector3(0, 0.07, 0.04), 0.045, 0.038, 0.13, 6, Color("e8a33a"))
	m.blob(t, Vector3(0, 0.235, 0.04), Vector3(0.035, 0.038, 0.035), Color("e2b98f"))
	m.blob(t, Vector3(0, 0.258, 0.048), Vector3(0.034, 0.02, 0.032), Color("5b4636"))
	for side: float in [-1.0, 1.0]:
		var oar := Transform3D(Basis(Vector3.BACK, -side * 1.94), Vector3(side * beam * 0.85, 0.11, 0.02))
		m.cylinder(oar, Vector3.ZERO, 0.009, 0.009, 0.36, 4, Color("b98a55"))
		m.box(oar, Vector3(0, 0.33, 0), Vector3(0.012, 0.09, 0.045), Color("b98a55"))
	return m.commit()
