class_name CityLife
extends Node3D
## Bounded visual residents and service markers. Never changes simulation state.
## Walkers keep to the sidewalks, a few people idle by shops, earning buildings
## send up small "+$" coins and ambient birds/cloud shadows drift overhead.
## Everything stands on the sculpted land: walkers, shoppers and coins use the
## terrain surface (bridge decks included) and warning bubbles sit above the pad.

const RESIDENT: PackedScene = preload("res://models/resident.tscn")
const COIN_FONT: Font = preload("res://fonts/lilita_one_regular.ttf")
const MAX_RESIDENTS: int = 12
const MAX_MARKERS: int = 16
const MAX_GATHERING: int = 4
const MAX_IDLE: int = 4
const MAX_COINS: int = 5
const COIN_INTERVAL: float = 1.6
const COIN_LIFETIME: float = 1.5
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
## Walker routes are stored 0.2 off the cell centre; the visible path is the kerb.
const ROUTE_OFFSET: float = 0.2
const SIDEWALK: float = 0.44
const GROUND: float = 0.065
const SHIRTS: Array[Color] = [Color("4fa6a8"), Color("c8553d"), Color("edc76a"), Color("f0a8a0"), Color("7184a5"), Color("fffcf4"), Color("8fd3c1"), Color("2f8a57")]
const TROUSERS: Array[Color] = [Color("27384a"), Color("1e2b24"), Color("8b6f4e"), Color("3c4f6b")]
const HAIR: Array[Color] = [Color("1d1714"), Color("d8b46a"), Color("6b4a2b"), Color("a0522d"), Color("3b2a20"), Color("9a958f"), Color("2a211c")]
const SKIN: Array[Color] = [Color("f1c9a5"), Color("dba37a"), Color("8d5a3b"), Color("e8b994"), Color("c98f63")]
const CAPS: Array[Color] = [Color("d64933"), Color("2f8a57"), Color("4fa6a8"), Color("27384a")]
const SHOES: Array[Color] = [Color("f4f4f0"), Color("3a3f45"), Color("8b6f4e")]
const BAGS: Array[Color] = [Color("e8913a"), Color("2f4f7f"), Color("c8553d"), Color("3a3f45")]
const JOGGER_SHIRTS: Array[Color] = [Color("d64933"), Color("4fa6a8"), Color("edc76a"), Color("8fd3c1")]
## Everyday looks, cycled by index: casual, cap, long hair, jogger (shorts, quicker),
## backpack, and someone walking a dog.
const LOOKS: Array[String] = ["casual", "cap", "long_hair", "jogger", "backpack", "dog"]
## Seconds of quiet after a terrain edit before parked people, bubbles and coins re-seat.
const REGROUND_DELAY: float = 0.2
var _square_time: float = 0.0

var active: bool = false:
	set(value):
		active = value
		traffic.active = value
		lake_life.active = value
var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		traffic.reduced_motion = value
		ambient.reduced_motion = value
		lake_life.reduced_motion = value
		if value:
			_hide_coins()
var traffic := CityTraffic.new()
var ambient := CityAmbient.new()
var lake_life := CityLakeLife.new()
## Sculpted land (the Builder's); null keeps the old flat ground (menu backdrop, tests).
var terrain: CityTerrain:
	set(value):
		if terrain == value:
			return
		if terrain != null and terrain.changed.is_connected(_on_terrain_changed):
			terrain.changed.disconnect(_on_terrain_changed)
		terrain = value
		traffic.terrain = value
		ambient.terrain = value
		lake_life.terrain = value
		if terrain != null:
			terrain.changed.connect(_on_terrain_changed)
		reground()
var walkers: Array[Dictionary] = []
var warning_cells: Dictionary = {}
var _people := Node3D.new()
var _markers := Node3D.new()
var _gathering := Node3D.new()
var _idle := Node3D.new()
var _coins := Node3D.new()
var _state: DataMap
var _economy: CityEconomy
var _catalog: Array[Structure] = []
var _heights: Array[float] = []
var _roads: Array[Vector2i] = []
var _last_population: int = -1
var _visible_population: int = 0
## Building tops that currently earn money (read from the economy, never written).
var _earners: PackedVector3Array = PackedVector3Array()
var _coin_clock: float = 0.0
var _coin_cursor: int = 0
var _coin_age: PackedFloat32Array = PackedFloat32Array()
var _coin_origin: PackedVector3Array = PackedVector3Array()
## Earner cells with their roof heights, so coin anchors can re-seat on the pads.
var _earner_cells: Array[Vector2i] = []
var _earner_roofs: PackedFloat32Array = PackedFloat32Array()
var _reground_in: float = -1.0
var reground_count: int = 0


func _ready() -> void:
	add_child(_people)
	add_child(_markers)
	add_child(traffic)
	add_child(_gathering)
	add_child(_idle)
	add_child(_coins)
	add_child(ambient)
	add_child(lake_life)
	ambient.reduced_motion = reduced_motion
	lake_life.reduced_motion = reduced_motion
	lake_life.active = active
	if terrain == null and get_parent() != null and get_parent().get("terrain") is CityTerrain:
		terrain = get_parent().get("terrain")
	for i: int in range(MAX_COINS):
		var coin := Label3D.new()
		coin.text = "+$"
		coin.font = COIN_FONT
		coin.font_size = 44
		coin.pixel_size = 0.0055
		coin.outline_size = 12
		coin.modulate = Color("ffd35c")
		coin.outline_modulate = Color("6b4210")
		coin.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		coin.no_depth_test = true
		coin.render_priority = 1
		coin.visible = false
		_coins.add_child(coin)
		_coin_age.append(-1.0)
		_coin_origin.append(Vector3.ZERO)


## Still life for the menu backdrop: the sample city as if fully settled, with
## residents and vehicles placed but frozen (the menu pauses the city), no coins
## or warning labels. Visual only; nothing here reaches the player's map.
static func backdrop(sample: DataMap, catalog: Array[Structure], library: MeshLibrary, motion_reduced: bool) -> CityLife:
	var state := sample.duplicate(true) as DataMap
	var economy := CityEconomy.new()
	economy.rebuild(state, catalog)
	state.play_mode = "showcase"
	state.population = economy.target_population
	var life := CityLife.new()
	life.name = "BackdropLife"
	life.reduced_motion = motion_reduced
	life.configure(catalog, library)
	life.set_markers_visible(false)
	life.rebuild(state, economy)
	return life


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
	_frame_ambient()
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
		_refresh_idle(supported)
		_refresh_earners(supported)
	_last_population = population


func _process(delta: float) -> void:
	if _reground_in >= 0.0:
		_reground_in -= delta
		if _reground_in < 0.0:
			reground()
	if not active or reduced_motion:
		return
	var step: float = minf(delta, 0.25)
	var turn_weight: float = 1.0 - exp(-9.0 * step)
	if _gathering.get_child_count() > 0:
		_square_time = fmod(_square_time + step, TAU)
		for i: int in range(_gathering.get_child_count()):
			var visitor := _gathering.get_child(i) as Node3D
			# Turn in pairs towards neighbours at the fountain.
			if visitor.has_meta("facing"):
				visitor.rotation.y = float(visitor.get_meta("facing")) + cos(_square_time) * (0.62 if i % 2 == 0 else -0.62)
	for walker: Dictionary in walkers:
		# Dog walkers stop for a sniff, looking around, then carry on.
		if float(walker.get("wait_seconds", 0.0)) > 0.0:
			walker.wait_seconds = maxf(0.0, float(walker.wait_seconds) - step)
			walker.heading = float(walker.pause_heading) + sin(PI * float(walker.wait_seconds) / 1.8) * 0.95
			_place_walker(walker)
			(walker.left_leg as Node3D).rotation.x = 0.0
			(walker.right_leg as Node3D).rotation.x = 0.0
			continue
		var path: PackedVector3Array = walker.path
		var position_value: Vector3 = walker.position
		var segment: int = walker.segment
		var remaining: float = step * float(walker.speed)
		var hops: int = 0
		while remaining > 0.0 and hops < path.size() + 1:
			var target: Vector3 = path[(segment + 1) % path.size()]
			var direction: Vector3 = target - position_value
			var distance: float = direction.length()
			if distance > 0.001:
				walker.goal = atan2(direction.x, direction.z)
			if distance <= remaining:
				position_value = target
				remaining -= distance
				segment = (segment + 1) % path.size()
				if str(walker.get("kind", "")) == "dog" and segment == 6 % path.size():
					walker.pause_heading = walker.heading
					walker.wait_seconds = 1.8
					remaining = 0.0
				hops += 1
			else:
				position_value = position_value.move_toward(target, remaining)
				remaining = 0.0
		walker.position = position_value
		walker.segment = segment
		walker.heading = lerp_angle(float(walker.heading), float(walker.goal), turn_weight)
		walker.phase = float(walker.phase) + step * 9.0
		_place_walker(walker)
		var stride: float = sin(float(walker.phase)) * 0.5
		(walker.left_leg as Node3D).rotation.x = stride
		(walker.right_leg as Node3D).rotation.x = -stride
	_advance_coins(step)
	ambient.advance(step)


func _place_walker(walker: Dictionary) -> void:
	var node: Node3D = walker.node
	var at: Vector3 = walker.position
	# The kerb is GROUND above the road surface; a small bounce sells the step.
	at.y = ground_y(at.x, at.z) + GROUND + absf(sin(float(walker.phase))) * 0.012
	node.position = at
	node.rotation.y = float(walker.heading)


## Height of the surface people and vehicles use (0 on flat ground, deck on bridges).
func ground_y(x: float, z: float) -> float:
	return terrain.surface_y(x, z) if terrain != null else 0.0


## Height of a built cell's pad (where its structure stands).
func pad_y(cell: Vector2i) -> float:
	return terrain.cell_height(cell) if terrain != null else 0.0


func _on_terrain_changed(_rect: Rect2i) -> void:
	_reground_in = REGROUND_DELAY


## Re-seat everything that stands still on the land after it changed under it:
## walkers and vehicles (they also follow it every frame while moving), shoppers,
## the fountain crowd, warning bubbles and coin anchors.
func reground() -> void:
	_reground_in = -1.0
	reground_count += 1
	for walker: Dictionary in walkers:
		_place_walker(walker)
	traffic.reground()
	for parent: Node3D in [_gathering, _idle]:
		for child: Node in parent.get_children():
			var node := child as Node3D
			node.position.y = ground_y(node.position.x, node.position.z) + GROUND
	for child: Node in _markers.get_children():
		var bubble := child as Node3D
		if bubble.has_meta("lift"):
			bubble.position.y = _bubble_height(bubble.get_meta("lift"))
	_place_earners()


## The kerb line a walker follows: offset from the road centre on one side, around
## curved corner tiles on a real arc (the asphalt curves around the inner corner),
## and back along the same kerb instead of crossing the road at the turnaround.
func kerb_path(route: PackedVector3Array, side: float) -> PackedVector3Array:
	var centres := PackedVector3Array()
	# Only the outbound half; the route retraces the same cells on the way back.
	for i: int in range(route.size() / 2 + 1):
		centres.append(route[i] - Vector3(ROUTE_OFFSET, 0.0, ROUTE_OFFSET))
	var path := PackedVector3Array()
	var kerb: float = side
	for i: int in range(centres.size()):
		var centre: Vector3 = centres[i]
		var d_in: Vector3 = (centre - centres[i - 1]) if i > 0 else (centres[i + 1] - centre if centres.size() > 1 else Vector3.BACK)
		var d_out: Vector3 = (centres[i + 1] - centre) if i < centres.size() - 1 else d_in
		var offset_in: Vector3 = Vector3(-d_in.z, 0.0, d_in.x) * kerb * SIDEWALK
		if i == 0 or i == centres.size() - 1:
			# Walk ends turn around on the shared tile edge, whatever shape the tile is.
			path.append(centre + (d_out if i == 0 else -d_in) * 0.5 + offset_in)
		elif d_out.is_equal_approx(-d_in):
			# Dead end inside the route: turn around on the same kerb.
			path.append(centre + offset_in)
			kerb = -kerb
		elif d_out.is_equal_approx(d_in):
			path.append(centre + offset_in)
		else:
			var pivot: Vector3 = centre + (d_out - d_in) * 0.5
			var radius: float = 0.5 - SIDEWALK if offset_in.dot(pivot - centre) > 0.0 else 0.5 + SIDEWALK
			for k: int in range(5):
				var angle: float = k / 4.0 * PI * 0.5
				path.append(pivot + (-d_out * cos(angle) + d_in * sin(angle)) * radius)
	for i: int in range(path.size() - 2, -1, -1):
		path.append(path[i])
	for i: int in range(path.size()):
		path[i].y = GROUND
	return path


func _spawn(index: int) -> void:
	var route: PackedVector3Array = route_for(index)
	if route.size() < 2:
		return
	var node := MeshInstance3D.new()
	node.mesh = _person_mesh(index, ["LegLeft", "LegRight"])
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var legs: Array[MeshInstance3D] = []
	for leg_name: String in ["LegLeft", "LegRight"]:
		var leg := MeshInstance3D.new()
		leg.mesh = ToyMesh.bake(RESIDENT, _leg_colors(index), PackedStringArray(), leg_name)
		leg.position = Vector3(-0.026 if leg_name == "LegLeft" else 0.026, 0.1, 0.0)
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(leg)
		legs.append(leg)
	_people.add_child(node)
	var path: PackedVector3Array = kerb_path(route, 1.0 if index % 2 == 0 else -1.0)
	var initial: int = index % (path.size() - 1)
	var direction: Vector3 = path[initial + 1] - path[initial]
	var walker: Dictionary = {"node": node, "route": route, "path": path, "segment": initial, "position": path[initial],
		"heading": atan2(direction.x, direction.z), "goal": atan2(direction.x, direction.z),
		"phase": float(index), "speed": {"jogger": 0.78, "dog": 0.36}.get(look(index), 0.42 + (index % 3) * 0.06), "left_leg": legs[0], "right_leg": legs[1],
		"kind": look(index), "wait_seconds": 0.0, "pause_heading": 0.0}
	_place_walker(walker)
	walkers.append(walker)


static func look(index: int) -> String:
	return LOOKS[index % LOOKS.size()]


## Trousers (or shorts over bare shins for joggers) and shoes.
static func _leg_colors(index: int) -> Dictionary:
	var colors: Dictionary = {"Leg": TROUSERS[index % TROUSERS.size()], "LegShoe": SHOES[index % SHOES.size()]}
	if look(index) == "jogger":
		colors["LegShin"] = SKIN[index % SKIN.size()]
	return colors


## Cached variants: shirt, trousers, skin, hair, and per look a cap, long hair, a
## backpack or a dog on a lead.
static func _person_mesh(index: int, skip_parts: Array[String]) -> Mesh:
	var style: String = look(index)
	var skip := PackedStringArray(skip_parts)
	if style != "cap":
		skip.append_array(["HatCap", "HatCapBrim"])
	if style != "long_hair":
		skip.append("HairLong")
		if index % 3 == 1:
			skip.append("HairBack")
	if style != "backpack":
		skip.append("Bag")
	if style != "dog":
		skip.append("Dog")
	var shirt: Color = JOGGER_SHIRTS[index % JOGGER_SHIRTS.size()] if style == "jogger" else SHIRTS[index % SHIRTS.size()]
	var colors: Dictionary = {"Shirt": shirt, "Hip": TROUSERS[index % TROUSERS.size()], "Hair": HAIR[index % HAIR.size()],
		"Head": SKIN[index % SKIN.size()], "HatCap": CAPS[index % CAPS.size()], "Bag": BAGS[index % BAGS.size()]}
	colors.merge(_leg_colors(index))
	return ToyMesh.bake(RESIDENT, colors, skip)


func route_for(index: int) -> PackedVector3Array:
	var route := PackedVector3Array()
	if _roads.is_empty():
		return route
	var current: Vector2i = _roads[(index * 3) % _roads.size()]
	var previous := Vector2i(1000, 1000)
	route.append(Vector3(current.x + ROUTE_OFFSET, GROUND, current.y + ROUTE_OFFSET))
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
		route.append(Vector3(current.x + ROUTE_OFFSET, GROUND, current.y + ROUTE_OFFSET))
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
		var node := MeshInstance3D.new()
		node.mesh = _person_mesh(i + 5, [])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gathering.add_child(node)
		var spot := Vector2(point.x + offsets[i].x, point.y + offsets[i].y)
		node.position = Vector3(spot.x, ground_y(spot.x, spot.y) + GROUND, spot.y)
		node.rotation.y = atan2(-offsets[i].x, -offsets[i].y)
		node.set_meta("facing", node.rotation.y)


## A couple of shoppers stand on the kerb in front of connected shops.
func _refresh_idle(supported: int) -> void:
	_clear(_idle)
	if supported <= 0:
		return
	for cell: DataStructure in _state.structures:
		if _idle.get_child_count() >= MAX_IDLE:
			return
		if _catalog[cell.structure].kind != CityEconomy.COMMERCE:
			continue
		for direction: Vector2i in DIRECTIONS:
			if not _economy.connected_roads.has(cell.position + direction):
				continue
			var front := Vector3(direction.x, 0.0, direction.y)
			var across := Vector3(-direction.y, 0.0, direction.x)
			for j: int in range(2):
				if _idle.get_child_count() >= MAX_IDLE:
					break
				var node := MeshInstance3D.new()
				node.mesh = _person_mesh(_idle.get_child_count() * 3 + 2, [])
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.position = Vector3(cell.position.x, 0.0, cell.position.y) + front * 0.62 + across * (0.16 if j == 0 else -0.06)
				node.position.y = ground_y(node.position.x, node.position.z) + GROUND
				# Window-shopping: face the shop, the second one half turned to chat.
				node.rotation.y = atan2(-front.x, -front.z) + (0.0 if j == 0 else 1.2)
				_idle.add_child(node)
			break


func _refresh_earners(supported: int) -> void:
	_earner_cells.clear()
	_earner_roofs.clear()
	if supported > 0 and not _state.is_creative():
		for cell: DataStructure in _state.structures:
			var kind: int = _catalog[cell.structure].kind
			if kind not in [CityEconomy.HOUSING, CityEconomy.COMMERCE] or not _economy._next_to_road(cell.position):
				continue
			_earner_cells.append(cell.position)
			_earner_roofs.append(_heights[cell.structure])
	_place_earners()


## Coins rise from the roof: the pad height plus the building's own height.
func _place_earners() -> void:
	_earners.resize(_earner_cells.size())
	for i: int in range(_earner_cells.size()):
		var cell: Vector2i = _earner_cells[i]
		_earners[i] = Vector3(cell.x, pad_y(cell) + _earner_roofs[i] + 0.12, cell.y)


func _advance_coins(step: float) -> void:
	for i: int in range(MAX_COINS):
		var age: float = _coin_age[i]
		if age < 0.0:
			continue
		age += step
		var coin: Label3D = _coins.get_child(i)
		if age >= COIN_LIFETIME:
			_coin_age[i] = -1.0
			coin.visible = false
			continue
		_coin_age[i] = age
		var t: float = age / COIN_LIFETIME
		coin.position = _coin_origin[i] + Vector3(0.0, 0.62 * (1.0 - pow(1.0 - t, 3.0)), 0.0)
		var pop: float = minf(1.0, age / 0.14)
		coin.scale = Vector3.ONE * (0.6 + 0.5 * pop - 0.1 * clampf((age - 0.14) / 0.2, 0.0, 1.0))
		var alpha: float = 1.0 - clampf((t - 0.6) / 0.4, 0.0, 1.0)
		coin.modulate.a = alpha
		coin.outline_modulate.a = alpha
	if _earners.is_empty():
		return
	_coin_clock += step
	if _coin_clock < COIN_INTERVAL:
		return
	_coin_clock = 0.0
	for i: int in range(MAX_COINS):
		if _coin_age[i] < 0.0:
			# Stride through the earners so coins hop around town rather than repeating.
			_coin_cursor = (_coin_cursor + 7) % _earners.size()
			_coin_origin[i] = _earners[_coin_cursor]
			_coin_age[i] = 0.0
			var coin: Label3D = _coins.get_child(i)
			coin.position = _coin_origin[i]
			coin.scale = Vector3.ONE * 0.6
			coin.visible = true
			return


func _hide_coins() -> void:
	for i: int in range(_coin_age.size()):
		_coin_age[i] = -1.0
		(_coins.get_child(i) as Node3D).visible = false


func _frame_ambient() -> void:
	if _roads.is_empty():
		ambient.set_area(Vector3.ZERO, 4.0)
		return
	var low := Vector2(_roads[0])
	var high := Vector2(_roads[0])
	for road: Vector2i in _roads:
		low = low.min(Vector2(road))
		high = high.max(Vector2(road))
	var middle: Vector2 = (low + high) * 0.5
	ambient.set_area(Vector3(middle.x, 0.0, middle.y), (high - low).length() * 0.25)


func _refresh_markers() -> void:
	_clear(_markers)
	warning_cells.clear()
	var groups: Dictionary = {}
	var order: Array[String] = []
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
		# One calm bubble per problem type per nearby cluster (seed ± 3 cells) instead of one per building.
		var key: String = ""
		for existing: String in order:
			var origin: Vector2i = groups[existing].origin
			if groups[existing].message == message and maxi(absi(origin.x - cell.position.x), absi(origin.y - cell.position.y)) <= 3:
				key = existing
				break
		if key.is_empty():
			key = str(order.size())
			groups[key] = {"message": message, "cells": [], "height": 0.0, "origin": cell.position, "lift": []}
			order.append(key)
		(groups[key].cells as Array).append(cell.position)
		groups[key].height = maxf(float(groups[key].height), _heights[cell.structure])
		(groups[key].lift as Array).append([cell.position, _heights[cell.structure]])
	for key: String in order:
		if _markers.get_child_count() >= MAX_MARKERS:
			break
		var group: Dictionary = groups[key]
		var cells: Array = group.cells
		var center := Vector2.ZERO
		for point: Vector2i in cells:
			center += Vector2(point)
		center /= float(cells.size())
		var anchor: Vector2i = cells[0]
		for point: Vector2i in cells:
			if Vector2(point).distance_squared_to(center) < Vector2(anchor).distance_squared_to(center):
				anchor = point
		var bubble: Sprite3D = _marker_bubble(str(group.message), Vector3(anchor.x, _bubble_height(group.lift), anchor.y), _markers.get_child_count(), cells.size())
		bubble.set_meta("lift", group.lift)
		_markers.add_child(bubble)


## A group's bubble floats just above its tallest roof, counting each cell's pad.
func _bubble_height(lift: Array) -> float:
	var top: float = -INF
	for entry: Array in lift:
		top = maxf(top, pad_y(entry[0]) + float(entry[1]))
	return top + 0.12


## Round, colour-coded problem bubble that keeps a readable on-screen size and shrinks when zoomed out.
func _marker_bubble(message: String, at: Vector3, index: int, count: int) -> Sprite3D:
	var icon: String = {"Đường": "road", "Điện": "power", "Nước": "water", "Công suất": "gauge", "Chờ dân": "people"}.get(message, "road")
	var bubble := Sprite3D.new()
	bubble.name = "Warning" + str(index)
	bubble.texture = load("res://sprites/ui/marker_%s.svg" % icon) as Texture2D
	bubble.position = at
	bubble.offset = Vector2(0, bubble.texture.get_height() * 0.5)
	bubble.render_priority = 10
	_marker_look(bubble)
	bubble.set_meta("warning", message)
	bubble.set_meta("rest", bubble.offset)
	bubble.set_meta("count", count)
	if count > 1:
		# Count badge at the bubble's upper right, drawn above it.
		var badge := Sprite3D.new()
		badge.texture = load("res://sprites/ui/marker_badge.svg") as Texture2D
		badge.offset = Vector2(38, bubble.texture.get_height() - 26)
		badge.render_priority = 11
		_marker_look(badge)
		badge.set_meta("rest", badge.offset)
		bubble.add_child(badge)
		var number := Label3D.new()
		number.text = str(count) if count < 10 else "9+"
		number.font = load("res://fonts/lilita_one_regular.ttf") as Font
		number.font_size = 40
		number.outline_size = 0
		number.modulate = Color.WHITE
		number.offset = badge.offset + Vector2(0, 2)
		number.render_priority = 12
		number.outline_render_priority = 11
		_marker_look(number)
		number.set_meta("rest", number.offset)
		bubble.add_child(number)
	var tween: Tween = bubble.create_tween().set_loops()
	var start: float = float(index) * 1.3
	tween.tween_method(_bob_marker.bind(bubble), start, start + TAU, 1.8)
	_bob_marker(start, bubble)
	return bubble


## Shared by the Sprite3D bubble/badge and the Label3D count.
func _marker_look(node: GeometryInstance3D) -> void:
	node.set("fixed_size", true)
	node.set("pixel_size", 0.0002)
	node.set("billboard", BaseMaterial3D.BILLBOARD_ENABLED)
	node.set("no_depth_test", true)
	node.set("shaded", false)
	node.set("texture_filter", BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _bob_marker(phase: float, bubble: Sprite3D) -> void:
	var lift: float = 0.0 if reduced_motion or not active else sin(phase) * 8.0
	# Full size up close; about 70% when the whole town is in view, 60% at the farthest zoom.
	var scale: float = 1.0
	var camera: Camera3D = bubble.get_viewport().get_camera_3d() if bubble.is_inside_tree() else null
	if camera != null:
		scale = clampf(40.0 / maxf(camera.global_position.distance_to(bubble.global_position), 1.0), 0.6, 1.0)
	for node: Node in [bubble] + bubble.get_children():
		node.set("pixel_size", 0.0002 * scale)
		node.set("offset", (node.get_meta("rest") as Vector2) + Vector2(0, lift))


func _clear(parent: Node3D) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
