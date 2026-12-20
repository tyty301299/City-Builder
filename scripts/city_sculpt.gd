class_name CitySculpt
extends Node
## Terrain sculpting session: chosen tool, brush size and strength, the active stroke and
## the brush ring. Sculpting is free in every mode and never touches money; pins in
## CityTerrain keep built cells and unowned land still. CityGame routes the view's
## one-finger strokes here and the HUD's buttons through `_action`.

signal state_changed
signal stroke_changed(active: bool)

enum Tool { RAISE, LOWER, FLATTEN, SMOOTH, WATER, LEVEL }

const TOOL_NAMES: Array[String] = ["Nâng", "Hạ", "Làm phẳng", "Làm mượt", "Đào nước", "Mực nước"]
const TOOL_ICONS: Array[String] = ["raise", "lower", "flatten", "smooth", "dig", "level"]
const TERRAIN_TOOLS: Array[int] = [CityTerrain.Tool.RAISE, CityTerrain.Tool.LOWER, CityTerrain.Tool.FLATTEN,
	CityTerrain.Tool.SMOOTH, CityTerrain.Tool.WATER]
## Ring colours: raise warm, lower cool, water blue, flatten and smooth neutral.
const TOOL_COLORS: Array[Color] = [Color(1.0, 0.82, 0.45), Color(0.62, 0.78, 1.0), Color(0.97, 0.96, 0.9),
	Color(0.97, 0.96, 0.9), Color(0.35, 0.8, 1.0), Color(0.35, 0.8, 1.0)]
const SIZE_NAMES: Array[String] = ["Nhỏ", "Vừa", "Lớn"]
const RADII: Array[float] = [1.2, 2.4, 4.0]
const STRENGTH_NAMES: Array[String] = ["Nhẹ", "Mạnh"]
## Metres per second at the brush centre for raise/lower; blend rate for the others.
const LIFT_RATES: Array[float] = [1.1, 2.8]
const BLEND_RATES: Array[float] = [0.7, 1.6]
const WATER_STEP: float = 0.05
## A lone finger rests this long before the land moves, so a quick two-finger touch
## never leaves a dent; a second finger within the grace window reverts the stroke.
const HOLD_DELAY: float = 0.06
const SECOND_FINGER_WINDOW: float = 0.3
const TICK_SECONDS: float = 0.12
const FLOOD_MARGIN: float = 0.03
const FLOOD_MESSAGE := "Nước dâng sẽ ngập công trình. Hãy giữ mực nước thấp hơn."

var active: bool = false
var tool: int = Tool.RAISE
var size_index: int = 1
var strength_index: int = 0
var terrain: CityTerrain
## Materials that draw the brush ring (land and the edit grid).
var materials: Array[ShaderMaterial] = []
## Callable(screen_position) -> Variant world point; used for the idle ring at screen centre.
var screen_ground: Callable
var reduced_motion: bool = false
var stroke_active: bool = false
var undo_count: int = 0
var _stroke_time: float = 0.0
var _point := Vector2.ZERO
var _has_point: bool = false
var _target: float = 0.0
var _moved: bool = false
var _tick: float = 0.0
var _pulse: float = 0.0
var _hover := Vector2.ZERO
var _hover_until: int = 0
var _ring := Vector3.ZERO
var _water_open: bool = false


func radius() -> float:
	return RADII[size_index]


func is_brush_tool() -> bool:
	return tool != Tool.LEVEL


func enter() -> void:
	if active:
		return
	active = true
	tool = clampi(tool, 0, Tool.LEVEL)
	undo_count = 0
	# Undo covers this session only: later building may have reshaped the land.
	terrain.clear_undo()
	state_changed.emit()


func exit() -> void:
	if not active:
		return
	end_stroke()
	commit_water()
	active = false
	undo_count = 0
	terrain.clear_undo()
	_set_ring(Vector3.ZERO)
	state_changed.emit()


func set_tool(value: int) -> void:
	if value < 0 or value > Tool.LEVEL:
		return
	end_stroke()
	commit_water()
	tool = value
	state_changed.emit()


func set_size(value: int) -> void:
	size_index = clampi(value, 0, RADII.size() - 1)
	state_changed.emit()


func set_strength(value: int) -> void:
	strength_index = clampi(value, 0, LIFT_RATES.size() - 1)
	state_changed.emit()


## Start a stroke at a world point under the finger (null when the ray missed).
func begin_stroke(world: Variant) -> bool:
	end_stroke()
	if not active or not is_brush_tool() or not world is Vector3:
		return false
	terrain.begin_stroke()
	stroke_active = true
	_stroke_time = 0.0
	_moved = false
	_tick = 0.0
	_point = Vector2(world.x, world.z)
	_has_point = true
	# Flatten levels to the height where the stroke started, like Cities: Skylines.
	_target = terrain.height_at(_point.x, _point.y)
	stroke_changed.emit(true)
	return true


func move_stroke(world: Variant) -> void:
	if stroke_active and world is Vector3:
		_point = Vector2(world.x, world.z)


## End the stroke. One undo step when the land changed. `interrupted` (a second finger
## landed) right after the touch reverts the stroke: two fingers never sculpt.
func end_stroke(interrupted: bool = false) -> bool:
	if not stroke_active:
		return false
	stroke_active = false
	var kept: bool = terrain.end_stroke()
	if kept and interrupted and _stroke_time < SECOND_FINGER_WINDOW:
		terrain.undo()
		kept = false
	if kept:
		undo_count = mini(undo_count + 1, CityTerrain.UNDO_LIMIT)
	stroke_changed.emit(false)
	state_changed.emit()
	return kept


func can_undo() -> bool:
	return active and undo_count > 0 and terrain.can_undo()


func undo() -> bool:
	end_stroke()
	commit_water()
	if not can_undo() or not terrain.undo():
		return false
	undo_count -= 1
	state_changed.emit()
	return true


## Apply the brush for one frame. Returns true when the land moved.
func step(delta: float) -> bool:
	if not stroke_active or not _has_point:
		return false
	_stroke_time += delta
	if _stroke_time < HOLD_DELAY:
		return false
	var kind: int = TERRAIN_TOOLS[tool]
	var rate: float = LIFT_RATES[strength_index] if kind in [CityTerrain.Tool.RAISE, CityTerrain.Tool.LOWER] else BLEND_RATES[strength_index]
	var touched: Rect2i = terrain.apply_brush(kind, _point, radius(), rate, minf(delta, 0.05), _target)
	if not touched.has_area():
		return false
	_moved = true
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK_SECONDS
		if not reduced_motion:
			CityFeedback.haptic(6)
	return true


## Live water preview while the slider moves (and the + / − buttons). The first call
## opens an undo step that commit_water() closes. A level that would flood a built cell
## is refused: the water stops at the highest safe level and the message explains why.
func preview_water(value: float, occupied: Array[Vector2i]) -> String:
	end_stroke()
	var level: float = clampf(snappedf(value, 0.01), CityTerrain.MIN_WATER, CityTerrain.MAX_WATER)
	var message: String = ""
	if level > terrain.water_level + 0.0001 and not flooded_cells(level, occupied).is_empty():
		message = FLOOD_MESSAGE
		level = maxf(terrain.water_level, minf(level, safe_water_limit(occupied)))
	if is_equal_approx(level, terrain.water_level):
		return message
	if not _water_open:
		terrain.begin_stroke()
		_water_open = true
	terrain.set_water_level(level)
	return message


## Close the water change as one undo step. True when the level changed.
func commit_water() -> bool:
	if not _water_open:
		return false
	_water_open = false
	var kept: bool = terrain.end_stroke()
	if kept:
		undo_count = mini(undo_count + 1, CityTerrain.UNDO_LIMIT)
	state_changed.emit()
	return kept


## One-shot water change (buttons, tests). Returns an error message or "".
func set_water(value: float, occupied: Array[Vector2i]) -> String:
	var message: String = preview_water(value, occupied)
	commit_water()
	return message


## Built cells whose lowest ground would sit under `level` (bridge decks excepted).
func flooded_cells(level: float, occupied: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell: Vector2i in occupied:
		if terrain.decks.has(cell):
			continue
		if terrain.cell_range(cell).x <= level + FLOOD_MARGIN:
			result.append(cell)
	return result


## Highest water that floods nothing built, for the slider's safe range.
func safe_water_limit(occupied: Array[Vector2i]) -> float:
	var limit: float = CityTerrain.MAX_WATER
	for cell: Vector2i in occupied:
		if not terrain.decks.has(cell):
			limit = minf(limit, floorf((terrain.cell_range(cell).x - FLOOD_MARGIN - 0.001) * 100.0) / 100.0)
	return clampf(limit, CityTerrain.MIN_WATER, CityTerrain.MAX_WATER)


## Mouse hover in the Mac preview moves the idle ring.
func hover(world: Variant) -> void:
	if world is Vector3:
		_hover = Vector2(world.x, world.z)
		_hover_until = Time.get_ticks_msec() + 1500


func _process(delta: float) -> void:
	if not active:
		return
	step(delta)
	if not is_brush_tool():
		_set_ring(Vector3.ZERO)
		return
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
	# A soft breathing ring while the land moves; steady otherwise.
	var size: float = radius()
	if stroke_active and _stroke_time >= HOLD_DELAY and not reduced_motion:
		_pulse += delta * 7.0
		size *= 1.0 + 0.045 * sin(_pulse)
	else:
		_pulse = 0.0
	_set_ring(Vector3(center.x, center.y, size))


func _set_ring(ring: Vector3) -> void:
	if ring.is_equal_approx(_ring) and not ring.is_zero_approx():
		return
	_ring = ring
	var tint: Color = TOOL_COLORS[tool]
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("brush", ring)
		material.set_shader_parameter("brush_color", tint)
