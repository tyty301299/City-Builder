class_name CityLife
extends Node3D
## Bounded visual residents and service markers. Never changes simulation state.

const RESIDENT: PackedScene = preload("res://models/resident.tscn")
const MAX_RESIDENTS: int = 12
const MAX_MARKERS: int = 16
const MAX_GATHERING: int = 4
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const SHIRTS: Array[Color] = [Color("347d78"), Color("c56848"), Color("d4b052"), Color("7184a5")]

var active: bool = false:
	set(value):
		active = value
		traffic.active = value
var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		traffic.reduced_motion = value
var traffic := CityTraffic.new()
var walkers: Array[Dictionary] = []
var warning_cells: Dictionary = {}
var _people := Node3D.new()
var _markers := Node3D.new()
var _gathering := Node3D.new()
var _state: DataMap
var _economy: CityEconomy
var _catalog: Array[Structure] = []
var _heights: Array[float] = []
var _roads: Array[Vector2i] = []
var _last_population: int = -1
var _visible_population: int = 0


func _ready() -> void:
	add_child(_people)
	add_child(_markers)
	add_child(traffic)
	add_child(_gathering)


func configure(catalog: Array[Structure], library: MeshLibrary) -> void:
	_catalog = catalog
	for i: int in range(catalog.size()):
		_heights.append(library.get_item_mesh(i).get_aabb().end.y)


func set_markers_visible(enabled: bool) -> void:
	_markers.visible = enabled


func rebuild(state: DataMap, economy: CityEconomy) -> void:
	_state = state
	_economy = economy
	var previous_roads: Array[Vector2i] = _roads.duplicate()
	_roads.clear()
	for road: Vector2i in economy.connected_roads:
		_roads.append(road)
	_roads.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x if a.x != b.x else a.y < b.y)
	if previous_roads != _roads:
		_clear(_people)
		walkers.clear()
	traffic.rebuild(economy, mini(state.population, economy.target_population))
	_last_population = -1
	update_population(state.population)


func update_population(population: int) -> void:
	if _state == null:
		return
	_visible_population = population
	var supported: int = mini(population, _economy.target_population)
	traffic.update_population(supported)
	var desired: int = mini(MAX_RESIDENTS, ceili(supported / 12.0)) if _roads.size() > 1 else 0
	while walkers.size() > desired:
		var removed: Dictionary = walkers.pop_back()
		var node: Node3D = removed.node
		_people.remove_child(node)
		node.queue_free()
	while walkers.size() < desired:
		_spawn(walkers.size())
	if (population > 0) != (_last_population > 0) or _last_population < 0:
		_refresh_markers()
		_refresh_gathering(supported)
	_last_population = population


func _process(delta: float) -> void:
	if not active or reduced_motion:
		return
	for walker: Dictionary in walkers:
		var node: Node3D = walker.node
		var route: PackedVector3Array = walker.route
		var remaining: float = minf(delta, 0.25) * float(walker.speed)
		var hops: int = 0
		while remaining > 0.0 and hops < route.size() + 1:
			var target: Vector3 = route[(int(walker.segment) + 1) % route.size()]
			var direction: Vector3 = target - node.position
			var distance: float = direction.length()
			if distance > 0.001:
				node.rotation.y = atan2(direction.x, direction.z)
			if distance <= remaining:
				node.position = target
				remaining -= distance
				walker.segment = (int(walker.segment) + 1) % route.size()
				hops += 1
			else:
				node.position = node.position.move_toward(target, remaining)
				remaining = 0.0
		walker.phase = float(walker.phase) + minf(delta, 0.25) * 8.0
		var stride: float = sin(float(walker.phase)) * 0.45
		(walker.left_leg as Node3D).rotation.x = stride
		(walker.right_leg as Node3D).rotation.x = -stride


func _spawn(index: int) -> void:
	var node := RESIDENT.instantiate() as Node3D
	var route: PackedVector3Array = route_for(index)
	_people.add_child(node)
	var initial: int = index % (route.size() - 1)
	node.position = route[initial]
	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = SHIRTS[index % SHIRTS.size()]
	(node.get_node("Body") as MeshInstance3D).material_override = shirt
	walkers.append({"node": node, "route": route, "segment": initial, "phase": float(index), "speed": 0.48 + (index % 3) * 0.06, "left_leg": node.get_node("LegLeft"), "right_leg": node.get_node("LegRight")})


func route_for(index: int) -> PackedVector3Array:
	var route := PackedVector3Array()
	if _roads.is_empty():
		return route
	var current: Vector2i = _roads[(index * 3) % _roads.size()]
	var previous := Vector2i(1000, 1000)
	route.append(Vector3(current.x + 0.20, 0.065, current.y + 0.20))
	for step: int in range(6):
		var choices: Array[Vector2i] = []
		for direction: Vector2i in DIRECTIONS:
			var point: Vector2i = current + direction
			if _economy.connected_roads.has(point) and point != previous:
				choices.append(point)
		if choices.is_empty():
			if _economy.connected_roads.has(previous):
				choices.append(previous)
			else:
				break
		previous = current
		current = choices[(index + step) % choices.size()]
		route.append(Vector3(current.x + 0.20, 0.065, current.y + 0.20))
	# Return along the same connected edges, avoiding a diagonal loop closure.
	for i: int in range(route.size() - 2, -1, -1):
		route.append(route[i])
	return route


func _refresh_gathering(supported: int) -> void:
	_clear(_gathering)
	if supported <= 0:
		return
	var project: Dictionary = CityNeighborhood.report(_state, _economy, _catalog)
	if not bool(project.found) or int(project.homes) < CityNeighborhood.REQUIRED_HOMES:
		return
	var point: Vector2i = project.cell
	var offsets: Array[Vector2] = [Vector2(-0.36, -0.36), Vector2(0.36, -0.36), Vector2(0.36, 0.36), Vector2(-0.36, 0.36)]
	for i: int in range(MAX_GATHERING):
		var node := RESIDENT.instantiate() as Node3D
		_gathering.add_child(node)
		node.position = Vector3(point.x + offsets[i].x, 0.065, point.y + offsets[i].y)
		node.rotation.y = atan2(-offsets[i].x, -offsets[i].y)
		var shirt := StandardMaterial3D.new()
		shirt.albedo_color = SHIRTS[i % SHIRTS.size()]
		(node.get_node("Body") as MeshInstance3D).material_override = shirt


func _refresh_markers() -> void:
	_clear(_markers)
	warning_cells.clear()
	for cell: DataStructure in _state.structures:
		var kind: int = _catalog[cell.structure].kind
		if kind not in [CityEconomy.HOUSING, CityEconomy.COMMERCE, CityEconomy.POWER, CityEconomy.WATER]:
			continue
		var message: String = ""
		if not _economy._next_to_road(cell.position):
			message = "Đường"
		elif kind == CityEconomy.HOUSING:
			if _economy.power == 0:
				message = "Điện"
			elif _economy.water == 0:
				message = "Nước"
			elif _economy.target_population < _economy.housing_capacity:
				message = "Công suất"
		elif kind == CityEconomy.COMMERCE and _visible_population == 0:
			message = "Chờ dân"
		if message.is_empty():
			continue
		warning_cells[cell.position] = message
		if _markers.get_child_count() >= MAX_MARKERS:
			continue
		_markers.add_child(_marker_bubble(message, Vector3(cell.position.x, _heights[cell.structure] + 0.12, cell.position.y), _markers.get_child_count()))


## Round, colour-coded problem bubble that keeps a readable on-screen size at any zoom.
func _marker_bubble(message: String, at: Vector3, index: int) -> Sprite3D:
	var icon: String = {"Đường": "road", "Điện": "power", "Nước": "water", "Công suất": "gauge", "Chờ dân": "people"}.get(message, "road")
	var bubble := Sprite3D.new()
	bubble.name = "Warning" + str(index)
	bubble.texture = load("res://sprites/ui/marker_%s.svg" % icon) as Texture2D
	bubble.position = at
	bubble.fixed_size = true
	bubble.pixel_size = 0.0002
	bubble.offset = Vector2(0, bubble.texture.get_height() * 0.5)
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.no_depth_test = true
	bubble.shaded = false
	bubble.render_priority = 10
	bubble.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.set_meta("warning", message)
	var tween: Tween = bubble.create_tween().set_loops()
	var start: float = float(index) * 1.3
	tween.tween_method(_bob_marker.bind(bubble), start, start + TAU, 1.8)
	return bubble


func _bob_marker(phase: float, bubble: Sprite3D) -> void:
	var rest: float = bubble.texture.get_height() * 0.5
	bubble.offset.y = rest if reduced_motion or not active else rest + sin(phase) * 8.0


func _clear(parent: Node3D) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
