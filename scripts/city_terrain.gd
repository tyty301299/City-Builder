class_name CityTerrain
extends Node3D
## Sculptable land under the city. One height sample every 0.25 world units over the
## 32x32 buildable land, drawn as a single grid mesh that the GPU displaces from a
## small half-float texture, so a brush stroke only rewrites a few texels per frame.
##
## Heights are relative: 0 is the old flat ground where structures used to sit (y = 0).
## The visible surface is drawn BASE below that, exactly like the flat ground before.
## Samples under built cells, outside the owned plot and on the land border are pinned:
## brushes never move them, so roads and buildings never float or sink while sculpting.

signal changed(rect: Rect2i)

enum Tool { RAISE, LOWER, SMOOTH, FLATTEN, WATER }

const ORIGIN := Vector2(-16.5, -16.5)
const EXTENT: float = 32.0
const RES: int = 4
const SIDE: int = 129
const BASE: float = -0.06
const MIN_HEIGHT: float = -1.6
const MAX_HEIGHT: float = 8.0
const DEFAULT_WATER: float = -0.3
const MIN_WATER: float = -0.9
const MAX_WATER: float = 0.6
## Depth the water brush digs to, below the water surface.
const LAKE_DEPTH: float = 0.75
const UNDO_LIMIT: int = 24
const GROUND_SHADER: Shader = preload("res://sprites/ground.gdshader")
const LAKE_SHADER: Shader = preload("res://sprites/lake.gdshader")

var heights := PackedFloat32Array()
var water_level: float = DEFAULT_WATER
var owned_half: float = 16.0
var land_material: ShaderMaterial
var lake_material: ShaderMaterial
var height_texture: ImageTexture
var _image: Image
var _pinned := PackedByteArray()
var _occupied: Dictionary = {}
var _undo: Array[Dictionary] = []
var _stroke: Dictionary = {}
var _land: MeshInstance3D
var _lake: MeshInstance3D
var _overlays: Array[ShaderMaterial] = []
## Bridge decks: cell -> deck height. Filled by whoever places roads over water.
var decks: Dictionary = {}
static var _grid_mesh: ArrayMesh
static var _BASE64 := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")


func _init() -> void:
	name = "Terrain"
	heights.resize(SIDE * SIDE)
	heights.fill(0.0)
	_pinned.resize(SIDE * SIDE)
	_image = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RH)
	_image.fill(Color(0, 0, 0))
	height_texture = ImageTexture.create_from_image(_image)
	land_material = ShaderMaterial.new()
	land_material.shader = GROUND_SHADER
	land_material.set_shader_parameter("edit_overlay", false)
	_bind(land_material)
	lake_material = ShaderMaterial.new()
	lake_material.shader = LAKE_SHADER
	_bind(lake_material)
	_land = MeshInstance3D.new()
	_land.name = "Land"
	_land.mesh = grid_mesh()
	_land.material_override = land_material
	_land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_land.extra_cull_margin = MAX_HEIGHT
	add_child(_land)
	_lake = MeshInstance3D.new()
	_lake.name = "Lakes"
	var plane := PlaneMesh.new()
	plane.size = Vector2(EXTENT, EXTENT)
	_lake.mesh = plane
	_lake.position = Vector3(ORIGIN.x + EXTENT * 0.5, 0.0, ORIGIN.y + EXTENT * 0.5)
	_lake.material_override = lake_material
	_lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lake)
	_rebuild_pins()
	_sync_water()


## One vertex per height sample, in world xz; the shader lifts each by its texel.
static func grid_mesh() -> ArrayMesh:
	if _grid_mesh != null:
		return _grid_mesh
	var vertices := PackedVector3Array()
	vertices.resize(SIDE * SIDE)
	var normals := PackedVector3Array()
	normals.resize(SIDE * SIDE)
	normals.fill(Vector3.UP)
	for j: int in range(SIDE):
		for i: int in range(SIDE):
			vertices[j * SIDE + i] = Vector3(ORIGIN.x + float(i) / RES, 0.0, ORIGIN.y + float(j) / RES)
	var indices := PackedInt32Array()
	indices.resize((SIDE - 1) * (SIDE - 1) * 6)
	var k: int = 0
	for j: int in range(SIDE - 1):
		for i: int in range(SIDE - 1):
			var a: int = j * SIDE + i
			# Alternate the diagonal so ridges do not all lean the same way.
			if (i + j) % 2 == 0:
				indices[k] = a; indices[k + 1] = a + 1; indices[k + 2] = a + SIDE
				indices[k + 3] = a + 1; indices[k + 4] = a + SIDE + 1; indices[k + 5] = a + SIDE
			else:
				indices[k] = a; indices[k + 1] = a + SIDE + 1; indices[k + 2] = a + SIDE
				indices[k + 3] = a; indices[k + 4] = a + 1; indices[k + 5] = a + SIDE + 1
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	_grid_mesh = ArrayMesh.new()
	_grid_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_grid_mesh.custom_aabb = AABB(Vector3(ORIGIN.x, MIN_HEIGHT + BASE, ORIGIN.y), Vector3(EXTENT, MAX_HEIGHT - MIN_HEIGHT, EXTENT))
	return _grid_mesh


func _bind(material: ShaderMaterial) -> void:
	material.set_shader_parameter("height_map", height_texture)
	material.set_shader_parameter("displaced", true)
	material.set_shader_parameter("terrain_origin", ORIGIN)
	material.set_shader_parameter("terrain_res", float(RES))
	material.set_shader_parameter("terrain_side", SIDE)
	material.set_shader_parameter("terrain_base", BASE)
	material.set_shader_parameter("water_level", water_level)


## The edit-mode grid (CityGame's Ground) follows the same surface, a hair above it.
func attach_overlay(ground: MeshInstance3D, material: ShaderMaterial) -> void:
	ground.mesh = grid_mesh()
	ground.position = Vector3(0.0, 0.012, 0.0)
	ground.extra_cull_margin = MAX_HEIGHT
	_bind(material)
	if not _overlays.has(material):
		_overlays.append(material)


func land_mesh() -> MeshInstance3D:
	return _land


func lake_mesh() -> MeshInstance3D:
	return _lake


# --- Sampling ---------------------------------------------------------------------

static func contains_world(x: float, z: float) -> bool:
	return x >= ORIGIN.x and z >= ORIGIN.y and x <= ORIGIN.x + EXTENT and z <= ORIGIN.y + EXTENT


func sample(i: int, j: int) -> float:
	return heights[clampi(j, 0, SIDE - 1) * SIDE + clampi(i, 0, SIDE - 1)]


## Bilinear height at a world position; 0 outside the land.
func height_at(x: float, z: float) -> float:
	if not contains_world(x, z):
		return 0.0
	var u: float = (x - ORIGIN.x) * RES
	var v: float = (z - ORIGIN.y) * RES
	var i: int = mini(int(u), SIDE - 2)
	var j: int = mini(int(v), SIDE - 2)
	var fu: float = u - i
	var fv: float = v - j
	var a: float = heights[j * SIDE + i]
	var b: float = heights[j * SIDE + i + 1]
	var c: float = heights[(j + 1) * SIDE + i]
	var d: float = heights[(j + 1) * SIDE + i + 1]
	return lerpf(lerpf(a, b, fu), lerpf(c, d, fu), fv)


## Height things travel on: a bridge deck where one spans the cell, else the land.
## Traffic, walkers and markers use this, never height_at directly.
func surface_y(x: float, z: float) -> float:
	if not decks.is_empty():
		var cell := Vector2i(roundi(x), roundi(z))
		if decks.has(cell):
			return float(decks[cell])
	return height_at(x, z)


## World-space point on the ground where structures stand.
func surface(x: float, z: float) -> Vector3:
	return Vector3(x, height_at(x, z), z)


func normal_at(x: float, z: float) -> Vector3:
	var e: float = 1.0 / RES
	var dx: float = height_at(x + e, z) - height_at(x - e, z)
	var dz: float = height_at(x, z + e) - height_at(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


## Sample index range covering a cell [x-0.5, x+0.5] inclusive of its edges.
static func cell_samples(cell: Vector2i) -> Rect2i:
	var i0: int = roundi((cell.x - 0.5 - ORIGIN.x) * RES)
	var j0: int = roundi((cell.y - 0.5 - ORIGIN.y) * RES)
	return Rect2i(i0, j0, RES + 1, RES + 1)


func cell_height(cell: Vector2i) -> float:
	var rect: Rect2i = cell_samples(cell)
	var total: float = 0.0
	for j: int in range(rect.position.y, rect.end.y):
		for i: int in range(rect.position.x, rect.end.x):
			total += sample(i, j)
	return total / float(rect.get_area())


## (lowest, highest) sample inside a cell.
func cell_range(cell: Vector2i) -> Vector2:
	var rect: Rect2i = cell_samples(cell)
	var low: float = INF
	var high: float = -INF
	for j: int in range(rect.position.y, rect.end.y):
		for i: int in range(rect.position.x, rect.end.x):
			var h: float = sample(i, j)
			low = minf(low, h)
			high = maxf(high, h)
	return Vector2(low, high)


## Corner heights of a cell: (-x-z, +x-z, -x+z, +x+z).
func cell_corners(cell: Vector2i) -> PackedFloat32Array:
	var rect: Rect2i = cell_samples(cell)
	return PackedFloat32Array([sample(rect.position.x, rect.position.y), sample(rect.end.x - 1, rect.position.y),
		sample(rect.position.x, rect.end.y - 1), sample(rect.end.x - 1, rect.end.y - 1)])


func is_water_cell(cell: Vector2i) -> bool:
	return cell_range(cell).x < water_level - 0.02


func is_underwater(x: float, z: float) -> bool:
	return contains_world(x, z) and height_at(x, z) < water_level


func is_flat(cell: Vector2i, tolerance: float = 0.02) -> bool:
	var span: Vector2 = cell_range(cell)
	return span.y - span.x <= tolerance


## Ray against the land surface (water counts as ground where it covers the land).
## Outside the land it falls back to the old y = 0 plane, so the countryside still taps.
func raycast(from: Vector3, direction: Vector3) -> Variant:
	if direction.y > -0.0001:
		return Plane(Vector3.UP, 0.0).intersects_ray(from, direction)
	var top: float = (MAX_HEIGHT + 0.5 - from.y) / direction.y
	var t: float = maxf(top, 0.0)
	var bottom: float = (MIN_HEIGHT - 0.5 - from.y) / direction.y
	var step: float = 0.12
	var previous_t: float = t
	var previous_gap: float = INF
	while t <= bottom:
		var p: Vector3 = from + direction * t
		var ground: float = maxf(height_at(p.x, p.z), water_level) if contains_world(p.x, p.z) else 0.0
		var gap: float = p.y - ground
		if gap <= 0.0:
			if previous_gap == INF:
				return p
			var lo: float = previous_t
			var hi: float = t
			for _k: int in range(20):
				var mid: float = (lo + hi) * 0.5
				var q: Vector3 = from + direction * mid
				var g: float = maxf(height_at(q.x, q.z), water_level) if contains_world(q.x, q.z) else 0.0
				if q.y - g > 0.0:
					lo = mid
				else:
					hi = mid
			return from + direction * hi
		previous_t = t
		previous_gap = gap
		t += step
	return Plane(Vector3.UP, 0.0).intersects_ray(from, direction)


# --- Pins ---------------------------------------------------------------------------

## Built cells, land outside the owned plot and the land border never move.
func set_pins(occupied: Array[Vector2i], half: float) -> void:
	_occupied.clear()
	for cell: Vector2i in occupied:
		_occupied[cell] = true
	owned_half = half
	_rebuild_pins()


func is_pinned(i: int, j: int) -> bool:
	return _pinned[j * SIDE + i] != 0


func _rebuild_pins() -> void:
	_pinned.fill(0)
	var lo: float = -0.5 - owned_half
	var hi: float = -0.5 + owned_half
	for j: int in range(SIDE):
		var z: float = ORIGIN.y + float(j) / RES
		for i: int in range(SIDE):
			var x: float = ORIGIN.x + float(i) / RES
			if i == 0 or j == 0 or i == SIDE - 1 or j == SIDE - 1 or x < lo - 0.001 or x > hi + 0.001 or z < lo - 0.001 or z > hi + 0.001:
				_pinned[j * SIDE + i] = 1
	for cell: Vector2i in _occupied:
		var rect: Rect2i = cell_samples(cell)
		for j: int in range(maxi(rect.position.y, 0), mini(rect.end.y, SIDE)):
			for i: int in range(maxi(rect.position.x, 0), mini(rect.end.x, SIDE)):
				_pinned[j * SIDE + i] = 1


# --- Editing ------------------------------------------------------------------------

## Smooth falloff brush. Returns the sample rect it touched (empty if nothing moved).
## `strength` is metres per second at the centre for raise/lower, a 0..1 blend rate
## for smooth/flatten/water. `target` is the flatten height.
func apply_brush(tool: Tool, center: Vector2, radius: float, strength: float, delta: float, target: float = 0.0) -> Rect2i:
	var i0: int = clampi(floori((center.x - radius - ORIGIN.x) * RES), 1, SIDE - 2)
	var i1: int = clampi(ceili((center.x + radius - ORIGIN.x) * RES), 1, SIDE - 2)
	var j0: int = clampi(floori((center.y - radius - ORIGIN.y) * RES), 1, SIDE - 2)
	var j1: int = clampi(ceili((center.y + radius - ORIGIN.y) * RES), 1, SIDE - 2)
	if i1 < i0 or j1 < j0:
		return Rect2i()
	var source: PackedFloat32Array = heights.duplicate() if tool == Tool.SMOOTH else heights
	var moved: bool = false
	var rate: float = clampf(strength * delta, 0.0, 1.0)
	for j: int in range(j0, j1 + 1):
		for i: int in range(i0, i1 + 1):
			if _pinned[j * SIDE + i] != 0:
				continue
			var p := Vector2(ORIGIN.x + float(i) / RES, ORIGIN.y + float(j) / RES)
			var d: float = p.distance_to(center) / radius
			if d >= 1.0:
				continue
			var w: float = 0.5 + 0.5 * cos(d * PI)
			var h: float = heights[j * SIDE + i]
			var next: float = h
			match tool:
				Tool.RAISE:
					next = h + strength * delta * w
				Tool.LOWER:
					next = h - strength * delta * w
				Tool.SMOOTH:
					var mean: float = (source[j * SIDE + i - 1] + source[j * SIDE + i + 1] + source[(j - 1) * SIDE + i] + source[(j + 1) * SIDE + i] + h * 2.0) / 6.0
					next = lerpf(h, mean, clampf(rate * 6.0 * w, 0.0, 1.0))
				Tool.FLATTEN:
					next = lerpf(h, target, clampf(rate * 4.0 * w, 0.0, 1.0))
				Tool.WATER:
					next = minf(h, lerpf(h, water_level - LAKE_DEPTH, clampf(rate * 4.0 * w, 0.0, 1.0)))
			next = clampf(next, MIN_HEIGHT, MAX_HEIGHT)
			if not is_equal_approx(next, h):
				heights[j * SIDE + i] = next
				moved = true
	if not moved:
		return Rect2i()
	var rect := Rect2i(i0, j0, i1 - i0 + 1, j1 - j0 + 1)
	_upload(rect)
	return rect


## Make a cell a flat pad at `height`, then ease the unpinned ring around it so the
## pad meets the surrounding land in a slope instead of a cliff. Pins are ignored for
## the pad itself (that is the point), but respected for the blend ring.
func flatten_cell(cell: Vector2i, height: float, blend: float = 1.0) -> Rect2i:
	height = clampf(height, MIN_HEIGHT, MAX_HEIGHT)
	var rect: Rect2i = cell_samples(cell)
	for j: int in range(maxi(rect.position.y, 0), mini(rect.end.y, SIDE)):
		for i: int in range(maxi(rect.position.x, 0), mini(rect.end.x, SIDE)):
			heights[j * SIDE + i] = height
	var ring: int = ceili(blend * RES)
	var outer := rect.grow(ring).intersection(Rect2i(1, 1, SIDE - 2, SIDE - 2))
	for j: int in range(outer.position.y, outer.end.y):
		for i: int in range(outer.position.x, outer.end.x):
			if rect.has_point(Vector2i(i, j)) or _pinned[j * SIDE + i] != 0:
				continue
			var dx: int = maxi(maxi(rect.position.x - i, i - (rect.end.x - 1)), 0)
			var dy: int = maxi(maxi(rect.position.y - j, j - (rect.end.y - 1)), 0)
			var t: float = clampf(float(maxi(dx, dy)) / float(ring + 1), 0.0, 1.0)
			var w: float = 0.5 + 0.5 * cos(t * PI)
			heights[j * SIDE + i] = lerpf(heights[j * SIDE + i], height, w)
	var touched := outer.merge(rect.intersection(Rect2i(0, 0, SIDE, SIDE)))
	_upload(touched)
	return touched


## Set a cell to a bilinear patch from four corner heights (roads on a slope).
## Corner order matches cell_corners().
func shape_cell(cell: Vector2i, corners: PackedFloat32Array) -> Rect2i:
	var rect: Rect2i = cell_samples(cell)
	for j: int in range(maxi(rect.position.y, 0), mini(rect.end.y, SIDE)):
		var fv: float = float(j - rect.position.y) / RES
		for i: int in range(maxi(rect.position.x, 0), mini(rect.end.x, SIDE)):
			var fu: float = float(i - rect.position.x) / RES
			heights[j * SIDE + i] = clampf(lerpf(lerpf(corners[0], corners[1], fu), lerpf(corners[2], corners[3], fu), fv), MIN_HEIGHT, MAX_HEIGHT)
	var touched := rect.intersection(Rect2i(0, 0, SIDE, SIDE))
	_upload(touched)
	return touched


func set_water_level(value: float) -> void:
	water_level = clampf(value, MIN_WATER, MAX_WATER)
	_sync_water()
	changed.emit(Rect2i(0, 0, SIDE, SIDE))


func _sync_water() -> void:
	land_material.set_shader_parameter("water_level", water_level)
	lake_material.set_shader_parameter("water_level", water_level)
	for material: ShaderMaterial in _overlays:
		material.set_shader_parameter("water_level", water_level)
	_lake.position.y = water_level + BASE
	_lake.visible = has_water()


func has_water() -> bool:
	for h: float in heights:
		if h < water_level:
			return true
	return false


# --- Undo ---------------------------------------------------------------------------

func begin_stroke() -> void:
	_stroke = {"heights": heights.duplicate(), "water": water_level}


## Keep the stroke only if it changed something.
func end_stroke() -> bool:
	if _stroke.is_empty():
		return false
	var changed_any: bool = _stroke.heights != heights or not is_equal_approx(float(_stroke.water), water_level)
	if changed_any:
		_undo.append(_stroke)
		if _undo.size() > UNDO_LIMIT:
			_undo.pop_front()
	_stroke = {}
	_lake.visible = has_water()
	return changed_any


func can_undo() -> bool:
	return not _undo.is_empty()


func undo() -> bool:
	if _undo.is_empty():
		return false
	var state: Dictionary = _undo.pop_back()
	# Built cells keep their current land: undo only rewinds sculpting, never a pad or road.
	var restored: PackedFloat32Array = state.heights
	for cell: Vector2i in _occupied:
		var rect: Rect2i = cell_samples(cell)
		for j: int in range(maxi(rect.position.y, 0), mini(rect.end.y, SIDE)):
			for i: int in range(maxi(rect.position.x, 0), mini(rect.end.x, SIDE)):
				restored[j * SIDE + i] = heights[j * SIDE + i]
	heights = restored
	water_level = float(state.water)
	_upload(Rect2i(0, 0, SIDE, SIDE))
	_sync_water()
	return true


func clear_undo() -> void:
	_undo.clear()
	_stroke = {}


# --- Whole-map state ----------------------------------------------------------------

func is_flat_map() -> bool:
	for h: float in heights:
		if absf(h) > 0.0005:
			return false
	return true


## Empty array means flat land (old saves, the sample city).
func export_heights() -> PackedFloat32Array:
	return PackedFloat32Array() if is_flat_map() else heights.duplicate()


func load_heights(values: PackedFloat32Array, level: float = DEFAULT_WATER) -> void:
	if values.size() == SIDE * SIDE:
		heights = values.duplicate()
		for k: int in range(heights.size()):
			heights[k] = clampf(heights[k], MIN_HEIGHT, MAX_HEIGHT)
	else:
		heights.fill(0.0)
	water_level = clampf(level, MIN_WATER, MAX_WATER)
	clear_undo()
	_upload(Rect2i(0, 0, SIDE, SIDE))
	_sync_water()


## Compact, lossless-to-1cm save form: base64 of zstd-compressed little-endian int16 cm.
static func encode_heights(values: PackedFloat32Array) -> String:
	if values.size() != SIDE * SIDE:
		return ""
	var bytes := PackedByteArray()
	bytes.resize(values.size() * 2)
	for k: int in range(values.size()):
		bytes.encode_s16(k * 2, clampi(roundi(values[k] * 100.0), -32000, 32000))
	return Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_ZSTD))


## Returns an empty array when the text is not a valid height field.
static func decode_heights(text: String) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	if text.is_empty() or text.length() > 400000:
		return result
	if text.length() % 4 != 0 or not _BASE64.search(text):
		return result
	var packed: PackedByteArray = Marshalls.base64_to_raw(text)
	if packed.is_empty():
		return result
	var bytes: PackedByteArray = packed.decompress(SIDE * SIDE * 2, FileAccess.COMPRESSION_ZSTD)
	if bytes.size() != SIDE * SIDE * 2:
		return result
	result.resize(SIDE * SIDE)
	for k: int in range(result.size()):
		var h: float = bytes.decode_s16(k * 2) / 100.0
		if h < MIN_HEIGHT - 0.001 or h > MAX_HEIGHT + 0.001:
			return PackedFloat32Array()
		result[k] = h
	return result


func _upload(rect: Rect2i) -> void:
	var r := rect.intersection(Rect2i(0, 0, SIDE, SIDE))
	for j: int in range(r.position.y, r.end.y):
		for i: int in range(r.position.x, r.end.x):
			_image.set_pixel(i, j, Color(heights[j * SIDE + i], 0.0, 0.0))
	height_texture.update(_image)
	if not _lake.visible:
		for j: int in range(r.position.y, r.end.y):
			for i: int in range(r.position.x, r.end.x):
				if heights[j * SIDE + i] < water_level:
					_lake.visible = true
					break
			if _lake.visible:
				break
	changed.emit(r)
