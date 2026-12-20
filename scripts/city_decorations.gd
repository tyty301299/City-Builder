class_name CityDecorations
extends Node3D
## Free tree and garden brush ("Cây & trang trí"). The player paints forests, single
## trees, hedges and flower beds with one finger, or wipes them with the eraser.
## Decorations are purely visual: they never touch money, population or any rule, so
## painting is free in every mode. They stand on the sculpted land and lean a little
## with its slope, never on water, roads or built cells, and leave a cell as soon as
## something is built there. One MultiMesh per kind keeps 4000 of them cheap; only the
## trees cast shadows. Saved in DataMap.decorations as 6-byte records (see `RECORD`).

signal state_changed
signal stroke_changed(active: bool)

enum Kind { PINE, OAK, EUCALYPTUS, HEDGE, FLOWERS }
enum Brush { FOREST, TREE, HEDGE, FLOWERS, ERASE }

const KIND_COUNT: int = 5
const TREE_KINDS: Array[int] = [Kind.PINE, Kind.OAK, Kind.EUCALYPTUS]
const BRUSH_NAMES: Array[String] = ["Rừng", "Cây lẻ", "Hàng rào", "Bồn hoa", "Xóa"]
const BRUSH_ICONS: Array[String] = ["forest", "tree", "hedge", "flowers", "eraser"]
## Ring colours: greens for planting, a soft red for the eraser.
const BRUSH_COLORS: Array[Color] = [Color(0.55, 0.92, 0.5), Color(0.62, 0.95, 0.55), Color(0.5, 0.86, 0.62),
	Color(1.0, 0.7, 0.86), Color(1.0, 0.5, 0.42)]
const SIZE_NAMES: Array[String] = ["Nhỏ", "Vừa", "Lớn"]
const RADII: Array[float] = [0.7, 1.5, 2.6]
const DENSITY_NAMES: Array[String] = ["Thưa", "Dày"]
## Smallest gap to a neighbour, per kind, when dense. Sparse spreads them further.
const SPACING: Array[float] = [0.44, 0.52, 0.5, 0.3, 0.34]
const SPARSE: float = 1.9
## Tries per brush tick for the scatter brushes, by brush size.
const ATTEMPTS: Array[int] = [2, 4, 8]
## How far each kind leans toward the slope normal (0 upright, 1 square to the land).
const LEAN: Array[float] = [0.25, 0.3, 0.25, 0.6, 0.8]
const CAP: int = 4000
const TICK: float = 0.05
const HOLD_DELAY: float = 0.06
const SECOND_FINGER_WINDOW: float = 0.3
const UNDO_LIMIT: int = 24
const RESEAT_DELAY: float = 0.35
## Steeper than this (normal.y) is a cliff: nothing grows there.
const MIN_UPRIGHT: float = 0.55
## Save record: u16 x, u16 z (millimetre-ish steps from the land corner), u8 kind, u8 yaw.
const RECORD: int = 6
const QUANT: float = 1024.0
const MAX_COORD: int = 32768
const FLOATS: int = 16
const FLOWER_COLORS: Array[Color] = [Color("f29bb8"), Color("f5d04e"), Color("f7f3ea"), Color("b58be0"), Color("e8604c"), Color("f2a04a")]
const SHADER: Shader = preload("res://sprites/scenery.gdshader")

var active: bool = false
var brush: int = Brush.FOREST
var size_index: int = 1
var density_index: int = 1
var terrain: CityTerrain
## Callable(Vector2i) -> bool: the cell may hold decorations (owned land, nothing built).
var site_ok: Callable
## Materials that draw the brush ring (the land).
var materials: Array[ShaderMaterial] = []
## Callable(screen_position) -> Variant world point; used for the idle ring at screen centre.
var screen_ground: Callable
var stroke_active: bool = false
var undo_count: int = 0
var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if _tree_material != null:
			_tree_material.set_shader_parameter("sway", 0.0 if value else 0.7)
var shadows: bool = true:
	set(value):
		shadows = value
		for kind: int in range(_nodes.size()):
			_nodes[kind].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if value and kind in TREE_KINDS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

var _points: Array[PackedVector2Array] = []
var _yaws: Array[PackedByteArray] = []
var _buffers: Array[PackedFloat32Array] = []
## Cell key -> Array of ids (kind * 65536 + slot).
var _buckets: Dictionary = {}
var _nodes: Array[MultiMeshInstance3D] = []
var _dirty: Array[bool] = []
var _undo: Array[Dictionary] = []
var _before: Dictionary = {}
var _stroke_time: float = 0.0
var _tick: float = 0.0
var _point := Vector2.ZERO
var _last := Vector2.ZERO
var _has_point: bool = false
var _hover := Vector2.ZERO
var _hover_until: int = 0
var _ring := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _reseat_rect := Rect2()
var _reseat_timer: Timer
var _tree_material: ShaderMaterial
var _low_material: ShaderMaterial
static var _meshes: Array[ArrayMesh] = []


func _init() -> void:
	name = "Decorations"
	for kind: int in range(KIND_COUNT):
		_points.append(PackedVector2Array())
		_yaws.append(PackedByteArray())
		_buffers.append(PackedFloat32Array())
		_dirty.append(false)
	_tree_material = ShaderMaterial.new()
	_tree_material.shader = SHADER
	_tree_material.set_shader_parameter("sway", 0.7)
	_low_material = ShaderMaterial.new()
	_low_material.shader = SHADER
	for kind: int in range(KIND_COUNT):
		var node := MultiMeshInstance3D.new()
		node.name = ["Pines", "Oaks", "Eucalypts", "Hedges", "Flowers"][kind]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = mesh(kind)
		node.multimesh = multimesh
		node.material_override = _tree_material if kind in TREE_KINDS else _low_material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in TREE_KINDS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_nodes.append(node)
	_reseat_timer = Timer.new()
	_reseat_timer.one_shot = true
	_reseat_timer.wait_time = RESEAT_DELAY
	_reseat_timer.timeout.connect(_reseat)
	add_child(_reseat_timer)
	_rng.seed = 7041


func attach(land: CityTerrain) -> void:
	terrain = land
	terrain.changed.connect(_on_terrain_changed)


# --- State --------------------------------------------------------------------------

func count() -> int:
	var total: int = 0
	for points: PackedVector2Array in _points:
		total += points.size()
	return total


func count_kind(kind: int) -> int:
	return _points[kind].size() if kind >= 0 and kind < KIND_COUNT else 0


## Instances drawn right now (hidden ones under water count, with a zero transform).
func drawn(kind: int) -> int:
	_flush()
	return _nodes[kind].multimesh.instance_count


func points(kind: int) -> PackedVector2Array:
	return _points[kind]


## World transform an instance is drawn with (tests and reviews).
func instance_transform(kind: int, slot: int) -> Transform3D:
	var buffer: PackedFloat32Array = _buffers[kind]
	var k: int = slot * FLOATS
	return Transform3D(Basis(Vector3(buffer[k], buffer[k + 4], buffer[k + 8]), Vector3(buffer[k + 1], buffer[k + 5], buffer[k + 9]),
		Vector3(buffer[k + 2], buffer[k + 6], buffer[k + 10])), Vector3(buffer[k + 3], buffer[k + 7], buffer[k + 11]))


func enter() -> void:
	if active:
		return
	active = true
	undo_count = 0
	_undo.clear()
	state_changed.emit()


func exit() -> void:
	if not active:
		return
	end_stroke()
	active = false
	undo_count = 0
	_undo.clear()
	_set_ring(Vector3.ZERO)
	state_changed.emit()


func set_brush(value: int) -> void:
	if value < 0 or value > Brush.ERASE:
		return
	end_stroke()
	brush = value
	state_changed.emit()


func set_size(value: int) -> void:
	size_index = clampi(value, 0, RADII.size() - 1)
	state_changed.emit()


func set_density(value: int) -> void:
	density_index = clampi(value, 0, DENSITY_NAMES.size() - 1)
	state_changed.emit()


func radius() -> float:
	match brush:
		Brush.TREE: return 0.4
		Brush.HEDGE: return 0.35
	return RADII[size_index]


# --- Strokes ------------------------------------------------------------------------

func begin_stroke(world: Variant) -> bool:
	end_stroke()
	if not active or not world is Vector3:
		return false
	stroke_active = true
	_stroke_time = 0.0
	_tick = 0.0
	_point = Vector2(world.x, world.z)
	_last = _point
	_has_point = true
	_before = _snapshot()
	stroke_changed.emit(true)
	return true


func move_stroke(world: Variant) -> void:
	if stroke_active and world is Vector3:
		_point = Vector2(world.x, world.z)


## End the stroke: one undo step when anything changed. A second finger right after the
## touch (`interrupted`) turns it into a camera gesture and reverts the stroke.
func end_stroke(interrupted: bool = false) -> bool:
	if not stroke_active:
		return false
	stroke_active = false
	var kept: bool = _changed_since(_before)
	if kept and interrupted and _stroke_time < SECOND_FINGER_WINDOW:
		_restore(_before)
		kept = false
	if kept:
		_undo.append(_before)
		if _undo.size() > UNDO_LIMIT:
			_undo.pop_front()
		undo_count = _undo.size()
	_before = {}
	stroke_changed.emit(false)
	state_changed.emit()
	return kept


func can_undo() -> bool:
	return active and not _undo.is_empty()


func undo() -> bool:
	end_stroke()
	if not can_undo():
		return false
	_restore(_undo.pop_back())
	undo_count = _undo.size()
	state_changed.emit()
	return true


## One brush tick at the stroke point. Returns how many decorations were added/removed.
func step(delta: float) -> int:
	if not stroke_active or not _has_point:
		return 0
	_stroke_time += delta
	if _stroke_time < HOLD_DELAY:
		return 0
	_tick -= delta
	if _tick > 0.0:
		return 0
	_tick = TICK
	var changes: int = dab(_point, _last)
	_last = _point
	if changes > 0 and not reduced_motion:
		CityFeedback.haptic(6)
	return changes


## Apply the brush once at `at` (coming from `from` for line brushes).
func dab(at: Vector2, from: Vector2 = at) -> int:
	var sparse: float = SPARSE if density_index == 0 else 1.0
	var made: int = 0
	match brush:
		Brush.ERASE:
			return erase_at(at, RADII[size_index])
		Brush.TREE:
			var spot: Vector2 = at + Vector2(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.12, 0.12))
			if add(TREE_KINDS[_rng.randi() % TREE_KINDS.size()], spot, _rng.randi() % 256, sparse * 1.6):
				made += 1
		Brush.HEDGE:
			# A trimmed hedge follows the finger: blocks along the path, turned to it.
			var path: Vector2 = at - from
			var yaw: int = posmod(roundi(atan2(-path.y, path.x) / TAU * 256.0), 256) if path.length() > 0.05 else 0
			var steps: int = clampi(ceili(path.length() / 0.34), 1, 14)
			for k: int in range(steps):
				if add(Kind.HEDGE, from.lerp(at, float(k + 1) / float(steps)), yaw, sparse):
					made += 1
		_:
			var attempts: int = ATTEMPTS[size_index] * (2 if density_index == 1 else 1)
			for k: int in range(attempts):
				var angle: float = _rng.randf() * TAU
				var spot: Vector2 = at + Vector2(cos(angle), sin(angle)) * sqrt(_rng.randf()) * RADII[size_index]
				var kind: int = Kind.FLOWERS
				if brush == Brush.FOREST:
					var pick: float = _rng.randf()
					kind = Kind.PINE if pick < 0.42 else (Kind.OAK if pick < 0.74 else Kind.EUCALYPTUS)
				if add(kind, spot, _rng.randi() % 256, sparse):
					made += 1
	return made


## Place one decoration if the spot is free land with room around it.
func add(kind: int, at: Vector2, yaw: int = 0, spread: float = 1.0) -> bool:
	if kind < 0 or kind >= KIND_COUNT or count() >= CAP or not can_grow(at):
		return false
	var gap: float = SPACING[kind] * spread
	var cell := Vector2i(roundi(at.x), roundi(at.y))
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			for id: int in _buckets.get(_key(cell + Vector2i(dx, dz)), []):
				var other: int = id >> 16
				var limit: float = (gap + SPACING[other] * spread) * 0.5
				if _points[other][id & 0xffff].distance_squared_to(at) < limit * limit:
					return false
	_append(kind, at, yaw)
	return true


## Free, dry, gently sloped land inside the city's plot with nothing built on it.
func can_grow(at: Vector2) -> bool:
	if terrain == null or not CityTerrain.contains_world(at.x, at.y):
		return false
	var cell := Vector2i(roundi(at.x), roundi(at.y))
	if site_ok.is_valid() and not bool(site_ok.call(cell)):
		return false
	if terrain.height_at(at.x, at.y) < terrain.water_level + 0.03:
		return false
	return terrain.normal_at(at.x, at.y).y >= MIN_UPRIGHT


func erase_at(at: Vector2, reach: float) -> int:
	var doomed: Array[int] = []
	var low := Vector2i(floori(at.x - reach - 0.5), floori(at.y - reach - 0.5))
	var high := Vector2i(ceili(at.x + reach + 0.5), ceili(at.y + reach + 0.5))
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			for id: int in _buckets.get(_key(Vector2i(x, z)), []):
				if _points[id >> 16][id & 0xffff].distance_squared_to(at) <= reach * reach:
					doomed.append(id)
	_remove_all(doomed)
	return doomed.size()


## Remove many at once: highest slot first, so swap-removal never moves a doomed one.
func _remove_all(ids: Array[int]) -> void:
	ids.sort()
	ids.reverse()
	for id: int in ids:
		_remove_id(id)


## Clear every cell the callable reports as taken (built). Returns how many went.
func clear_cells(taken: Callable) -> int:
	var doomed: Array[int] = []
	for key: int in _buckets.keys():
		if bool(taken.call(Vector2i((key >> 8) - 128, (key & 0xff) - 128))):
			doomed.append_array(_buckets[key])
	_remove_all(doomed)
	var removed: int = doomed.size()
	if removed > 0:
		# Building is never undone from here: keep undo honest.
		_undo.clear()
		undo_count = 0
		state_changed.emit()
	return removed


func clear() -> void:
	for kind: int in range(KIND_COUNT):
		_points[kind] = PackedVector2Array()
		_yaws[kind] = PackedByteArray()
		_buffers[kind] = PackedFloat32Array()
		_dirty[kind] = true
	_buckets.clear()
	_undo.clear()
	undo_count = 0
	_flush()


# --- Save form ----------------------------------------------------------------------

## Raw records for DataMap.decorations.
func export_bytes() -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(count() * RECORD)
	var offset: int = 0
	for kind: int in range(KIND_COUNT):
		var points: PackedVector2Array = _points[kind]
		var yaws: PackedByteArray = _yaws[kind]
		for slot: int in range(points.size()):
			bytes.encode_u16(offset, quantize(points[slot].x - CityTerrain.ORIGIN.x))
			bytes.encode_u16(offset + 2, quantize(points[slot].y - CityTerrain.ORIGIN.y))
			bytes[offset + 4] = kind
			bytes[offset + 5] = yaws[slot]
			offset += RECORD
	return bytes


## Replace everything with saved records (already validated by SaveStore).
func import_bytes(bytes: PackedByteArray) -> void:
	clear()
	_reseat_timer.stop()
	_reseat_rect = Rect2()
	for offset: int in range(0, bytes.size() - RECORD + 1, RECORD):
		var kind: int = bytes[offset + 4]
		if kind >= KIND_COUNT or count() >= CAP:
			continue
		_append(kind, record_point(bytes, offset), bytes[offset + 5])
	_flush()


static func quantize(value: float) -> int:
	return clampi(roundi(value * QUANT), 0, MAX_COORD)


static func record_point(bytes: PackedByteArray, offset: int) -> Vector2:
	return CityTerrain.ORIGIN + Vector2(bytes.decode_u16(offset), bytes.decode_u16(offset + 2)) / QUANT


## {"count", "data"}: base64 of zstd-compressed records.
static func encode(bytes: PackedByteArray) -> Dictionary:
	var data: String = "" if bytes.is_empty() else Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_ZSTD))
	return {"count": bytes.size() / RECORD, "data": data}


## Records from the save form, or null when it is malformed. Positions and kinds are
## range-checked here; SaveStore checks them against the plot and built cells.
static func decode(value: Variant) -> Variant:
	if not value is Dictionary:
		return null
	var document: Dictionary = value
	var amount: Variant = document.get("count")
	var text: Variant = document.get("data")
	if not (amount is int or amount is float) or not text is String:
		return null
	if not is_finite(float(amount)) or float(amount) != floorf(float(amount)) or float(amount) < 0.0 or float(amount) > CAP:
		return null
	var total: int = int(amount)
	if total == 0:
		return PackedByteArray() if str(text).is_empty() else null
	if str(text).length() > 200000 or str(text).length() % 4 != 0 or not RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(str(text)):
		return null
	var packed: PackedByteArray = Marshalls.base64_to_raw(str(text))
	if packed.is_empty():
		return null
	var bytes: PackedByteArray = packed.decompress(total * RECORD, FileAccess.COMPRESSION_ZSTD)
	if bytes.size() != total * RECORD:
		return null
	for offset: int in range(0, bytes.size(), RECORD):
		if bytes.decode_u16(offset) > MAX_COORD or bytes.decode_u16(offset + 2) > MAX_COORD or bytes[offset + 4] >= KIND_COUNT:
			return null
	return bytes


# --- Internals ----------------------------------------------------------------------

static func _key(cell: Vector2i) -> int:
	return ((cell.x + 128) << 8) | (cell.y + 128)


func _append(kind: int, at: Vector2, yaw: int) -> void:
	var slot: int = _points[kind].size()
	_points[kind].append(at)
	_yaws[kind].append(yaw & 0xff)
	_buffers[kind].resize((slot + 1) * FLOATS)
	_write(kind, slot)
	var key: int = _key(Vector2i(roundi(at.x), roundi(at.y)))
	if not _buckets.has(key):
		_buckets[key] = []
	(_buckets[key] as Array).append(kind * 65536 + slot)
	_dirty[kind] = true


func _remove_id(id: int) -> void:
	_remove(id >> 16, id & 0xffff)


## Swap-remove: the last instance of the kind takes the freed slot.
func _remove(kind: int, slot: int) -> void:
	var points: PackedVector2Array = _points[kind]
	var last: int = points.size() - 1
	_unbucket(kind * 65536 + slot, points[slot])
	if slot != last:
		var moved: Vector2 = points[last]
		var bucket: Array = _buckets[_key(Vector2i(roundi(moved.x), roundi(moved.y)))]
		bucket[bucket.find(kind * 65536 + last)] = kind * 65536 + slot
		_points[kind][slot] = moved
		_yaws[kind][slot] = _yaws[kind][last]
		for k: int in range(FLOATS):
			_buffers[kind][slot * FLOATS + k] = _buffers[kind][last * FLOATS + k]
	_points[kind].resize(last)
	_yaws[kind].resize(last)
	_buffers[kind].resize(last * FLOATS)
	_dirty[kind] = true


func _unbucket(id: int, at: Vector2) -> void:
	var key: int = _key(Vector2i(roundi(at.x), roundi(at.y)))
	var bucket: Array = _buckets.get(key, [])
	bucket.erase(id)
	if bucket.is_empty():
		_buckets.erase(key)


## Seat one instance on the land: terrain height, a lean toward the slope, its own yaw,
## size and tint. Under water it is hidden (zero scale) until the land dries again.
func _write(kind: int, slot: int) -> void:
	var at: Vector2 = _points[kind][slot]
	var seed_value: int = hash(Vector2i(roundi(at.x * 97.0), roundi(at.y * 89.0)))
	var vary: float = float(seed_value & 0xffff) / 65535.0
	var y: float = terrain.height_at(at.x, at.y) if terrain != null else 0.0
	var basis := Basis()
	if terrain != null and y < terrain.water_level + 0.03:
		basis = Basis.from_scale(Vector3.ZERO)
	else:
		var normal: Vector3 = terrain.normal_at(at.x, at.y) if terrain != null else Vector3.UP
		var lean := Quaternion(Vector3.UP, Vector3.UP.slerp(normal, LEAN[kind]).normalized())
		var size: float = lerpf(0.95, 1.05, vary) if kind == Kind.HEDGE else lerpf(0.78, 1.22, vary)
		basis = Basis(lean) * Basis(Vector3.UP, float(_yaws[kind][slot]) / 256.0 * TAU).scaled(Vector3.ONE * size)
	# Sink a touch so trunks never show a gap on a slope.
	var origin := Vector3(at.x, y + CityTerrain.BASE - 0.03, at.y)
	var tint: Color
	if kind == Kind.FLOWERS:
		tint = FLOWER_COLORS[(seed_value >> 16) % FLOWER_COLORS.size()].srgb_to_linear()
	else:
		var warm: float = float((seed_value >> 16) & 0xff) / 255.0
		tint = Color(0.9, 0.97, 0.88).lerp(Color(1.08, 1.04, 0.9), warm) * lerpf(0.92, 1.06, vary)
	var k: int = slot * FLOATS
	var buffer: PackedFloat32Array = _buffers[kind]
	buffer[k] = basis.x.x
	buffer[k + 1] = basis.y.x
	buffer[k + 2] = basis.z.x
	buffer[k + 3] = origin.x
	buffer[k + 4] = basis.x.y
	buffer[k + 5] = basis.y.y
	buffer[k + 6] = basis.z.y
	buffer[k + 7] = origin.y
	buffer[k + 8] = basis.x.z
	buffer[k + 9] = basis.y.z
	buffer[k + 10] = basis.z.z
	buffer[k + 11] = origin.z
	buffer[k + 12] = tint.r
	buffer[k + 13] = tint.g
	buffer[k + 14] = tint.b
	buffer[k + 15] = 1.0
	_buffers[kind] = buffer


func _flush() -> void:
	for kind: int in range(KIND_COUNT):
		if not _dirty[kind]:
			continue
		_dirty[kind] = false
		var multimesh: MultiMesh = _nodes[kind].multimesh
		multimesh.instance_count = _points[kind].size()
		if not _points[kind].is_empty():
			multimesh.buffer = _buffers[kind]


func _snapshot() -> Dictionary:
	var state: Dictionary = {"points": [], "yaws": [], "buffers": []}
	for kind: int in range(KIND_COUNT):
		(state.points as Array).append(_points[kind].duplicate())
		(state.yaws as Array).append(_yaws[kind].duplicate())
		(state.buffers as Array).append(_buffers[kind].duplicate())
	return state


func _changed_since(state: Dictionary) -> bool:
	if state.is_empty():
		return false
	for kind: int in range(KIND_COUNT):
		if (state.points as Array)[kind] != _points[kind]:
			return true
	return false


func _restore(state: Dictionary) -> void:
	for kind: int in range(KIND_COUNT):
		_points[kind] = ((state.points as Array)[kind] as PackedVector2Array).duplicate()
		_yaws[kind] = ((state.yaws as Array)[kind] as PackedByteArray).duplicate()
		_buffers[kind] = ((state.buffers as Array)[kind] as PackedFloat32Array).duplicate()
		_dirty[kind] = true
	_buckets.clear()
	for kind: int in range(KIND_COUNT):
		for slot: int in range(_points[kind].size()):
			var key: int = _key(Vector2i(roundi(_points[kind][slot].x), roundi(_points[kind][slot].y)))
			if not _buckets.has(key):
				_buckets[key] = []
			(_buckets[key] as Array).append(kind * 65536 + slot)
	_flush()


func _on_terrain_changed(rect: Rect2i) -> void:
	# Debounced: a brush stroke changes the land every frame; trees follow once it rests.
	var world := Rect2(CityTerrain.ORIGIN + Vector2(rect.position) / float(CityTerrain.RES), Vector2(rect.size) / float(CityTerrain.RES)).grow(0.3)
	_reseat_rect = world if not _reseat_rect.has_area() else _reseat_rect.merge(world)
	if count() > 0:
		_reseat_timer.start()


## Re-seat everything inside the changed land (height, lean, hidden under water).
func _reseat() -> void:
	var area: Rect2 = _reseat_rect
	_reseat_rect = Rect2()
	if not area.has_area():
		return
	for kind: int in range(KIND_COUNT):
		var points: PackedVector2Array = _points[kind]
		for slot: int in range(points.size()):
			if area.has_point(points[slot]):
				_write(kind, slot)
				_dirty[kind] = true
	_flush()


## Pending re-seat now (tests, saving).
func settle() -> void:
	if not _reseat_timer.is_stopped():
		_reseat_timer.stop()
		_reseat()


func hover(world: Variant) -> void:
	if world is Vector3:
		_hover = Vector2(world.x, world.z)
		_hover_until = Time.get_ticks_msec() + 1500


func _process(delta: float) -> void:
	if active:
		step(delta)
		_update_ring()
	_flush()


func _update_ring() -> void:
	var center: Vector2 = _point
	if not stroke_active:
		if Time.get_ticks_msec() < _hover_until:
			center = _hover
		else:
			var hit: Variant = null
			if screen_ground.is_valid():
				hit = screen_ground.call(get_viewport().get_visible_rect().size / 2.0)
			if not hit is Vector3:
				_set_ring(Vector3.ZERO)
				return
			center = Vector2(hit.x, hit.z)
	_set_ring(Vector3(center.x, center.y, radius()))


func _set_ring(ring: Vector3) -> void:
	if ring.is_equal_approx(_ring) and not ring.is_zero_approx():
		return
	_ring = ring
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("brush", ring)
		material.set_shader_parameter("brush_color", BRUSH_COLORS[brush])


# --- Low-poly toy meshes ------------------------------------------------------------

static func mesh(kind: int) -> ArrayMesh:
	if _meshes.is_empty():
		_meshes = [_pine(), _oak(), _eucalyptus(), _hedge(), _flowers()]
	return _meshes[kind]


## Conifer: three stacked cones on a short trunk.
static func _pine() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.cylinder(t, Vector3.ZERO, 0.06, 0.045, 0.3, 5, Color("7a5536"))
	m.cylinder(t, Vector3(0, 0.22, 0), 0.4, 0.0, 0.56, 7, Color("2f6b45"), 1.0)
	m.cylinder(t, Vector3(0, 0.5, 0), 0.31, 0.0, 0.5, 7, Color("387a4d"), 1.0)
	m.cylinder(t, Vector3(0, 0.78, 0), 0.21, 0.0, 0.46, 7, Color("438a56"), 1.0)
	return m.commit()


## Round park oak: a fat crown of three soft blobs.
static func _oak() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.cylinder(t, Vector3.ZERO, 0.07, 0.05, 0.48, 5, Color("7a5536"))
	m.blob(t, Vector3(0, 0.8, 0), Vector3(0.44, 0.38, 0.44), Color("4e9a3c"), 1.0, false, 21)
	m.blob(t, Vector3(0.17, 1.0, -0.08), Vector3(0.28, 0.25, 0.28), Color("5eaa46"), 1.0, false, 22)
	m.blob(t, Vector3(-0.19, 0.72, 0.13), Vector3(0.27, 0.24, 0.27), Color("478e37"), 1.0, false, 23)
	return m.commit()


## Gum tree: tall pale trunk, airy blue-green crowns.
static func _eucalyptus() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.cylinder(t, Vector3.ZERO, 0.055, 0.03, 1.1, 5, Color("e3dccb"))
	var branch := Transform3D(Basis(Vector3.FORWARD, -0.6), Vector3(0, 0.62, 0))
	m.cylinder(branch, Vector3.ZERO, 0.03, 0.018, 0.4, 4, Color("d9d0bd"))
	m.blob(t, Vector3(0.04, 1.12, 0.0), Vector3(0.34, 0.24, 0.32), Color("7da47a"), 1.0, false, 31)
	m.blob(t, Vector3(0.3, 0.92, 0.04), Vector3(0.22, 0.17, 0.22), Color("8bb085"), 1.0, false, 32)
	m.blob(t, Vector3(-0.12, 1.36, 0.06), Vector3(0.22, 0.18, 0.22), Color("88ad80"), 1.0, false, 33)
	return m.commit()


## Trimmed hedge block, long along X so painted rows read as one hedge.
static func _hedge() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.box(t, Vector3(0, 0.15, 0), Vector3(0.44, 0.3, 0.28), Color("3f7f3a"), 1.0)
	m.box(t, Vector3(0, 0.32, 0), Vector3(0.4, 0.05, 0.22), Color("4b8f42"), 1.0)
	return m.commit()


## Flower bed: a leafy mound with bright petals (tinted per bed).
static func _flowers() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.blob(t, Vector3(0, 0.06, 0), Vector3(0.3, 0.11, 0.27), Color("4f8f3a"), 0.0, false, 41, -0.3)
	var spots: Array[Vector3] = [Vector3(0.13, 0.16, 0.08), Vector3(-0.12, 0.17, 0.1), Vector3(0.03, 0.2, -0.13), Vector3(-0.16, 0.14, -0.09), Vector3(0.19, 0.13, -0.1), Vector3(0.0, 0.17, 0.18)]
	for i: int in range(spots.size()):
		var petal := Transform3D(Basis(Vector3.UP, 0.7 * i) * Basis(Vector3.RIGHT, 0.3), spots[i])
		m.box(petal, Vector3.ZERO, Vector3(0.11, 0.07, 0.11), Color.WHITE, 1.0)
	return m.commit()
