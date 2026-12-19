class_name LifeFeelChecks
extends RefCounted
## Camera feel, build feedback and decorative life: bounded, paused and visual-only.

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var game: Node3D = preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/life-feel-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await runner.get_tree().process_frame
	var backdrop: CityLife = game.get_node_or_null("MenuShowcase/BackdropLife")
	_check.call(backdrop != null and not backdrop.walkers.is_empty() and not backdrop.traffic.cars.is_empty() and not backdrop.active and backdrop._earners.is_empty() and b.gridmap.get_used_cells().is_empty(), "menu backdrop shows the settled sample with residents and traffic, frozen and separate from the player's map")
	var sample := load("res://sample map/map.res") as DataMap
	var economy := CityEconomy.new()
	economy.rebuild(sample, b.structures)
	_check.call(sample.population == 0 and economy.target_population > 0 and economy.power > 0 and economy.water > 0, "bundled sample has connected power and water so Bản mẫu fills with residents")
	game._action("create_sandbox")
	b.simulation_enabled = false
	b.set_process(false)
	b.life.set_process(false)
	b.life.traffic.set_process(false)
	_camera(game)
	_feedback(game)
	_life(game)
	b._dirty = false
	b._save_debounce.stop()
	b.feedback.reduced_motion = false
	game.queue_free()
	await runner.get_tree().process_frame


func _camera(game: Node3D) -> void:
	var view: Node3D = game.view
	view.set_process(false)
	view.input_enabled = true
	view.frame_cells([Vector3i.ZERO] as Array[Vector3i], true)
	var size: Vector2 = view.get_viewport().get_visible_rect().size
	var start: Vector2 = size * 0.5
	view.reset_gestures()
	view._press_pointer(0, start)
	for i: int in range(4):
		OS.delay_usec(4000)
		view._drag_pointer(0, start + Vector2(30.0 * (i + 1), 0.0))
	var released_at: Vector3 = view.camera_position
	view._release_pointer(0, start + Vector2(120.0, 0.0))
	view._process(1.0 / 30.0)
	_check.call(view.camera_position != released_at and view._glide != Vector3.ZERO, "a flicked pan keeps gliding after the finger lifts")
	for i: int in range(90):
		view._process(1.0 / 30.0)
	_check.call(view._glide == Vector3.ZERO and absf(view.camera_position.x) <= view.PAN_LIMIT and absf(view.camera_position.z) <= view.PAN_LIMIT, "camera glide eases out to rest inside the pan limits")
	view.reset_gestures()
	CityFeedback.motion_reduced = true
	view._press_pointer(0, start)
	for i: int in range(4):
		OS.delay_usec(4000)
		view._drag_pointer(0, start + Vector2(30.0 * (i + 1), 0.0))
	view._release_pointer(0, start + Vector2(120.0, 0.0))
	_check.call(view._glide == Vector3.ZERO, "reduced motion stops the camera where the finger lifts")
	view._apply_gesture({"from": start, "to": start + Vector2(100000, 0)})
	_check.call(view._overscroll == Vector3.ZERO and view.position.is_equal_approx(view.camera_position), "reduced motion keeps a hard edge instead of rubber banding")
	CityFeedback.motion_reduced = false
	view.reset_gestures()
	view._apply_gesture({"from": start, "to": start + Vector2(100000, 0)})
	var pulled: Vector3 = (view.position - view.camera_position).abs()
	_check.call(pulled.length() > 0.1 and pulled.x <= view.RUBBER + 0.001 and pulled.z <= view.RUBBER + 0.001, "dragging past the edge stretches a little with resistance")
	for i: int in range(60):
		view._process(1.0 / 30.0)
	_check.call(view._overscroll == Vector3.ZERO and view.position.distance_to(view.camera_position) < 0.05, "released overscroll springs back inside the limit")
	view.frame_cells([Vector3i.ZERO] as Array[Vector3i], true)
	var taps: Array[Vector2] = []
	var receive: Callable = func(point: Vector2) -> void: taps.append(point)
	view.world_tapped.connect(receive)
	view.set_zoom(60.0)
	var zoom_before: float = view.zoom
	for i: int in range(2):
		view._press_pointer(0, start)
		view._release_pointer(0, start)
	_check.call(taps.size() == 2 and is_equal_approx(view.zoom, maxf(view.MIN_ZOOM, zoom_before * view.DOUBLE_TAP_ZOOM)), "double tap zooms in one step and still reports both taps")
	var b: Node3D = game.builder
	for mode: int in [b.Mode.BUILD, b.Mode.DEMOLISH, b.Mode.MOVE, b.Mode.ROAD]:
		b.set_mode(mode)
		b.selection_changed.emit()
		view.set_zoom(60.0)
		for i: int in range(2):
			view._press_pointer(0, start)
			view._release_pointer(0, start)
		_check.call(is_equal_approx(view.zoom, 60.0), "a quick second tap in build tool %d picks a cell instead of zooming" % mode)
		view.reset_gestures()
	b.cancel_selection()
	b.set_mode(b.Mode.VIEW)
	b.selection_changed.emit()
	_check.call(view.plain_view, "leaving the build tools re-enables double-tap zoom")
	view.world_tapped.disconnect(receive)
	view.reset_gestures()
	view._last_tap_msec = -100000
	view.set_process(true)


func _feedback(game: Node3D) -> void:
	var b: Node3D = game.builder
	var feedback: CityFeedback = b.feedback
	feedback.reduced_motion = false
	feedback.clear_effects()
	var before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	b.gridmap.set_cell_item(Vector3i(4, 0, 4), 7)
	for i: int in range(30):
		feedback.placed(Vector2i(4, 4))
	_check.call(not feedback._tweens.is_empty() and feedback._tweens.size() <= CityFeedback.MAX_EFFECTS, "rapid placements keep build effects bounded")
	feedback.set_animation_active(false)
	var paused: bool = true
	for tween: Tween in feedback._tweens:
		paused = paused and not tween.is_running()
	_check.call(paused, "menu or background pauses build effects")
	feedback.set_animation_active(true)
	feedback.clear_effects()
	feedback.demolishing(Vector3i(4, 0, 4))
	_check.call(feedback._effects.get_child_count() >= 2, "selling shrinks a stand-in copy into dust")
	b.gridmap.set_cell_item(Vector3i(4, 0, 4), GridMap.INVALID_CELL_ITEM)
	feedback.clear_effects()
	feedback.upgraded(Vector2i(0, 0))
	feedback.arrivals([Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])
	feedback.clear_effects()
	_check.call(SaveStore.encode(b.snapshot(), b.structures) == before, "build feedback never changes the saved city")
	feedback.reduced_motion = true
	feedback.placed(Vector2i(0, 0))
	feedback.upgraded(Vector2i(0, 0))
	feedback.arrivals([Vector2i(0, 0)] as Array[Vector2i])
	var live: int = 0
	for child: Node in feedback._effects.get_children():
		live += 0 if child.is_queued_for_deletion() else 1
	_check.call(feedback._tweens.is_empty() and live == 0, "reduced motion skips pop, sparkle and confetti")
	feedback.reduced_motion = false


func _life(game: Node3D) -> void:
	var b: Node3D = game.builder
	var map: DataMap = b._fresh_city("campaign")
	map.structures.clear()
	map.population = 200
	map.peak_population = 200
	for x: int in range(-6, 7):
		_put(map, Vector2i(x, 0), 0)
	for x: int in range(-5, 6):
		_put(map, Vector2i(x, -1), 7)
		_put(map, Vector2i(x, 1), 8)
	_put(map, Vector2i(-6, 1), 15)
	_put(map, Vector2i(6, 1), 16)
	_put(map, Vector2i(-6, -1), 11)
	for cell: Vector2i in [Vector2i(7, 0), Vector2i(7, -1), Vector2i(7, -2)]:
		_put(map, cell, 0)
	b._apply_map(map)
	b.simulation_enabled = false
	var life: CityLife = b.life
	var traffic: CityTraffic = life.traffic
	_check.call(traffic.cars.size() >= 2 and traffic.cars.size() <= CityTraffic.MAX_CARS, "a busy street gets several vehicles")
	var right_lane: bool = true
	var apart: bool = true
	for i: int in range(traffic.cars.size()):
		var car: Dictionary = traffic.cars[i]
		var node: Node3D = car.node
		var heading: float = car.heading
		var centre: Vector3 = car.position + Vector3(CityTraffic.ROUTE_OFFSET, 0.0, CityTraffic.ROUTE_OFFSET)
		var right := Vector3(-cos(heading), 0.0, sin(heading))
		right_lane = right_lane and (node.position - centre).dot(right) > 0.1
		right_lane = right_lane and (node as MeshInstance3D).mesh.get_surface_count() == 1
		for j: int in range(i):
			apart = apart and node.position.distance_to((traffic.cars[j].node as Node3D).position) >= 0.3
	_check.call(right_lane, "vehicles keep to the right-hand lane as single-draw meshes")
	_check.call(apart, "vehicles never spawn on top of each other")
	var on_kerb: bool = not life.walkers.is_empty()
	for walker: Dictionary in life.walkers:
		for point: Vector3 in walker.path:
			on_kerb = on_kerb and _off_asphalt(b.economy.connected_roads, point)
	# A route through the curved corner at (7, 0), on both kerbs.
	var corner_route := PackedVector3Array()
	for cell: Vector2i in [Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0), Vector2i(7, -1), Vector2i(7, -2), Vector2i(7, -1), Vector2i(7, 0), Vector2i(6, 0), Vector2i(5, 0)]:
		corner_route.append(Vector3(cell.x + CityLife.ROUTE_OFFSET, CityLife.GROUND, cell.y + CityLife.ROUTE_OFFSET))
	for side: float in [1.0, -1.0]:
		for point: Vector3 in life.kerb_path(corner_route, side):
			on_kerb = on_kerb and _off_asphalt(b.economy.connected_roads, point)
	_check.call(on_kerb, "residents walk along the kerb, around curved corners, never across the asphalt")
	_check.call(life._idle.get_child_count() > 0 and life._idle.get_child_count() <= CityLife.MAX_IDLE, "a few shoppers idle in front of connected shops")
	_check.call(not life._earners.is_empty(), "earning homes and shops are known for coin pops")
	var before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	life.active = true
	var shown: int = 0
	for i: int in range(200):
		life._process(0.1)
		traffic._process(0.1)
		var visible_now: int = 0
		for coin: Node in life._coins.get_children():
			visible_now += 1 if (coin as Node3D).visible else 0
		shown = maxi(shown, visible_now)
	_check.call(shown > 0 and shown <= CityLife.MAX_COINS and life._coins.get_child_count() == CityLife.MAX_COINS, "coins rise from earners from a fixed pool")
	_check.call(SaveStore.encode(b.snapshot(), b.structures) == before, "life, coins and traffic never touch money or the save")
	var parked: Array[Vector3] = []
	for car: Dictionary in traffic.cars:
		parked.append((car.node as Node3D).position)
	var flowing: bool = true
	var travelled: Array[float] = []
	travelled.resize(parked.size())
	travelled.fill(0.0)
	for i: int in range(120):
		traffic._process(0.1)
		for j: int in range(parked.size()):
			var now: Vector3 = (traffic.cars[j].node as Node3D).position
			travelled[j] += now.distance_to(parked[j])
			parked[j] = now
	for distance: float in travelled:
		flowing = flowing and distance > 1.0
	_check.call(flowing, "every vehicle keeps moving; following distance never locks traffic")
	var bird: Transform3D = life.ambient._birds.multimesh.get_instance_transform(0)
	life.active = false
	life._process(0.5)
	_check.call(life.ambient._birds.multimesh.get_instance_transform(0) == bird, "paused city freezes the birds")
	life.active = true
	life.reduced_motion = true
	_check.call(not life.ambient._birds.visible and shown > 0 and not (life._coins.get_child(0) as Node3D).visible, "reduced motion hides birds and floating coins")
	life.reduced_motion = false
	life.active = false
	map = b._fresh_city("sandbox")
	map.structures.clear()
	map.population = 200
	for x: int in range(-3, 4):
		_put(map, Vector2i(x, 0), 0)
	_put(map, Vector2i(0, -1), 11)
	b._apply_map(map)
	_check.call(b.life._earners.is_empty(), "free-build cities earn nothing, so no coins pop")


## True when a point sits at least kerb distance from the road centre line of its tile
## (straight tiles: the axis; L-shaped tiles: the quarter arc). Junctions are not judged.
static func _off_asphalt(roads: Dictionary, point: Vector3) -> bool:
	var cell := Vector2i(roundi(point.x), roundi(point.z))
	if not roads.has(cell):
		return false
	var links: Array[Vector2i] = []
	for direction: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		if roads.has(cell + direction):
			links.append(direction)
	var local := Vector2(point.x - cell.x, point.z - cell.y)
	if links.size() == 2 and links[0] == -links[1]:
		var across := Vector2(-links[0].y, links[0].x)
		return absf(local.dot(across)) >= 0.4
	if links.size() == 2:
		var pivot := Vector2(links[0] + links[1]) * 0.5
		return absf(local.distance_to(pivot) - 0.5) >= 0.4
	return true


func _put(map: DataMap, position: Vector2i, item: int) -> void:
	var cell := DataStructure.new()
	cell.position = position
	cell.structure = item
	map.structures.append(cell)
