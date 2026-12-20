class_name LifeStageChecks
extends RefCounted

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/life-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await runner.get_tree().process_frame
	var map: DataMap = b._fresh_city("campaign")
	map.population = 80
	map.peak_population = 80
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		map.completed_objectives.append(str(objective.id))
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		map.seen_stories.append(str(story.id))
	for x: int in range(-3, 4):
		_put(map, Vector2i(x, 0), 0)
	for x: int in range(-2, 3):
		_put(map, Vector2i(x, -1), 7)
	_put(map, Vector2i(-3, 1), 15)
	_put(map, Vector2i(3, 1), 16)
	b._apply_map(map)
	game._start()
	_check.call(DisplayServer.get_name() != "headless" or not game.get_node("AudioStreamPlayer").playing, "headless gameplay never starts audio playback during tests or shutdown")
	b.simulation_enabled = false
	b.set_process(false)
	var catalog: Array[Structure] = b.structures
	var before: Dictionary = SaveStore.encode(b.snapshot(), catalog)
	var project: Dictionary = CityNeighborhood.report(b.snapshot(), b.economy, catalog)
	_check.call(project.unlocked and not project.complete and not project.found, "neighborhood project opens after the campaign population milestone without fabricating a fountain")
	var suggestion: Dictionary = CityNeighborhood.suggest(b.snapshot(), b.economy, catalog)
	_check.call(suggestion.has("index") and catalog[int(suggestion.index)].resource_path.ends_with("pavement-fountain.tres") and suggestion.homes >= 3, "project suggestion selects a fountain site serving at least three real connected homes")
	_check.call(CityDevelopment.owns(b.map, suggestion.cell) and b.gridmap.get_cell_item(Vector3i(suggestion.cell.x, 0, suggestion.cell.y)) == -1, "project suggestion stays on owned, unoccupied land")
	game._action("neighborhood")
	_check.call(game.hud._project_panel.visible and not game.hud._project_action.disabled and not game.hud._mission_button.visible, "optional project card opens without blocking the world")
	game._action("project_place")
	_check.call(b.mode == b.Mode.BUILD and not game.hud._project_panel.visible and b.index == suggestion.index and SaveStore.encode(b.snapshot(), catalog) == before, "project action opens an ordinary uncharged preview")
	b.cancel_selection()
	_check.call(SaveStore.encode(b.snapshot(), catalog) == before, "canceling project placement preserves all money and progress")
	game._action("neighborhood")
	game._action("project_place")
	game._open_menu()
	_check.call(b.mode == b.Mode.VIEW and not game._project_placement and SaveStore.encode(b.snapshot(), catalog) == before, "menu discards an unconfirmed project placement without charging")
	game._start()
	game._action("neighborhood")
	game._action("project_place")
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check.call(b.mode == b.Mode.VIEW and not game._project_placement and SaveStore.encode(b.snapshot(), catalog) == before, "background discards an unconfirmed project preview")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	game._action("neighborhood")
	game._action("project_place")
	b.map.cash = catalog[b.index].price - 1
	game._action("confirm")
	_check.call(b.mode == b.Mode.BUILD and b.gridmap.get_cell_item(b.selected_cell) == -1 and b.map.cash == catalog[b.index].price - 1, "project placement cannot bypass insufficient funds")
	b.map.cash = int(before.cash)
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	b._unhandled_input(enter)
	project = CityNeighborhood.report(b.snapshot(), b.economy, catalog)
	_check.call(project.complete and b.mode == b.Mode.VIEW and b.map.cash == int(before.cash) - int(project.price), "keyboard confirmation finishes one project purchase without an extra fee or reward")
	_check.call(b.economy.homes_with_park >= 3 and b.economy.community_squares > 0, "project benefit comes from real park coverage and the campaign square rule")
	_check.call(b.life._gathering.get_child_count() == CityLife.MAX_GATHERING, "qualifying populated fountain gains a bounded gathering")
	var committed: Dictionary = SaveStore.encode(b.snapshot(), catalog)
	game._action("neighborhood")
	game._action("project_place")
	_check.call(b.mode == b.Mode.VIEW and Vector2i(b.selected_cell.x, b.selected_cell.z) == project.cell and SaveStore.encode(b.snapshot(), catalog) == committed, "completed project action inspects the existing fountain without duplicating a building")
	_check.call(b.save_city(true) == OK and b.load_city() and CityNeighborhood.report(b.snapshot(), b.economy, catalog).complete, "completed layout survives save/reload using existing schema-four cells")
	_check.call(SaveStore.encode(b.snapshot(), catalog) == committed, "reload does not grant money or replay campaign progress for a derived project")
	await _traffic(game, runner)
	# Removing the project's road connection must revoke it and remove the gathering.
	var fountain: Vector2i = project.cell
	var source: Vector3i = Vector3i(fountain.x, 0, fountain.y)
	b.gridmap.set_cell_item(source, GridMap.INVALID_CELL_ITEM)
	b._rebuild_economy()
	b.changed.emit()
	_check.call(not CityNeighborhood.report(b.snapshot(), b.economy, catalog).complete and b.life._gathering.get_child_count() == 0, "demolishing the fountain removes the layout result and decorative gathering")
	b.gridmap.set_cell_item(Vector3i(7, 0, 7), 6)
	b._rebuild_economy()
	_check.call(not CityNeighborhood.report(b.snapshot(), b.economy, catalog).found, "a disconnected fountain does not complete a neighborhood")
	b.gridmap.set_cell_item(Vector3i(7, 0, 7), GridMap.INVALID_CELL_ITEM)
	var locked: DataMap = SaveStore.decode(before, catalog)
	locked.peak_population = 49
	locked.population = 20
	var economy := CityEconomy.new()
	economy.rebuild(locked, catalog)
	_check.call(not CityNeighborhood.report(locked, economy, catalog).unlocked and not CityNeighborhood.suggest(locked, economy, catalog).has("index"), "locked campaign project cannot open a paid preview")
	locked.play_mode = "sandbox"
	locked.completed_objectives.clear()
	locked.seen_stories.clear()
	_check.call(CityNeighborhood.report(locked, economy, catalog).unlocked and CityNeighborhood.suggest(locked, economy, catalog).has("index"), "Sandbox can use the project without a population unlock")
	var sparse: DataMap = b._fresh_city("sandbox")
	economy.rebuild(sparse, catalog)
	_check.call(not CityNeighborhood.suggest(sparse, economy, catalog).has("index"), "project gives recovery advice rather than a site that cannot meet the layout")
	var reversed: Array[Structure] = catalog.duplicate()
	reversed.reverse()
	var reordered: DataMap = SaveStore.decode(before, reversed)
	economy.rebuild(reordered, reversed)
	var reordered_suggestion: Dictionary = CityNeighborhood.suggest(reordered, economy, reversed)
	_check.call(reversed[int(reordered_suggestion.index)].resource_path.ends_with("pavement-fountain.tres"), "project uses stable model IDs after catalog reordering")
	b._apply_map(SaveStore.decode(before, catalog))
	await _ui_and_audio(game, runner)
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await runner.get_tree().process_frame
	Audio.enabled = true
	Audio.set_suspended(false)


func _traffic(game: Node3D, runner: Node) -> void:
	var b: Node3D = game.builder
	var traffic: CityTraffic = b.life.traffic
	traffic.set_process(false)
	_check.call(not traffic.cars.is_empty() and traffic.cars.size() <= CityTraffic.MAX_CARS, "supported neighborhood has a bounded number of illustrative cars")
	var valid: bool = true
	for car: Dictionary in traffic.cars:
		var route: PackedVector3Array = car.route
		for i: int in range(route.size()):
			var point: Vector2i = Vector2i(roundi(route[i].x + 0.08), roundi(route[i].z + 0.08))
			valid = valid and b.economy.connected_roads.has(point)
			if i > 0:
				valid = valid and is_equal_approx(route[i].distance_to(route[i - 1]), 1.0)
		valid = valid and route[0] == route[route.size() - 1]
	_check.call(valid, "every traffic route follows connected orthogonal edges and closes without diagonal shortcuts")
	var before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	var car: Node3D = traffic.cars[0].node
	var original: Vector3 = car.position
	b.life.active = true
	traffic._process(0.2)
	_check.call(car.position != original, "active decorative car moves on its road")
	var moved: Vector3 = car.position
	game._open_menu()
	traffic._process(1.0)
	_check.call(car.position == moved and not traffic.active, "menu freezes cars through the shared city activity state")
	game._start()
	b.life.reduced_motion = true
	traffic._process(1.0)
	_check.call(car.position == moved and traffic.reduced_motion, "reduced motion keeps cars static")
	b.life.reduced_motion = false
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	traffic._process(1.0)
	_check.call(car.position == moved and not traffic.active, "background freezes decorative traffic without advancing routes")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	b.simulation_enabled = false
	_check.call(SaveStore.encode(b.snapshot(), b.structures) == before, "traffic, pause and reduced motion never mutate economic or campaign state")
	traffic.update_population(100000)
	_check.call(traffic.cars.size() == traffic.capacity() and traffic.capacity() <= CityTraffic.MAX_CARS, "traffic stays capped (by road length and the global limit) even with a very large supported population")
	var kinds := {}
	for vehicle: Dictionary in traffic.cars:
		kinds[vehicle.kind] = true
	_check.call(kinds.has("hatch") and kinds.has("suv") and kinds.has("ute"), "traffic includes hatchbacks, SUVs and utes")
	var jogger: int = CityLife.LOOKS.find("jogger")
	_check.call(b.life.walkers.size() > jogger and b.life.walkers[jogger].kind == "jogger" and b.life.walkers[jogger].speed > b.life.walkers[0].speed, "joggers pass slower walkers")
	var visitor: Node3D = b.life._gathering.get_child(0)
	var facing: float = visitor.rotation.y
	var bus: Dictionary = {}
	for vehicle: Dictionary in traffic.cars:
		if vehicle.kind == "bus":
			bus = vehicle
	var dog: int = CityLife.LOOKS.find("dog")
	var bus_stopped: bool = bus.is_empty()
	var walker_stopped: bool = b.life.walkers.size() <= dog
	for tick in 400:
		b.life._process(0.1)
		traffic._process(0.1)
		bus_stopped = bus_stopped or float(bus.wait_seconds) > 0.0
		walker_stopped = walker_stopped or float(b.life.walkers[dog].wait_seconds) > 0.0
	_check.call(bus_stopped and walker_stopped, "buses and dog walkers pause along their routes")
	_check.call(not is_equal_approx(facing, visitor.rotation.y), "visitors turn to neighbours around the fountain")
	facing = visitor.rotation.y
	b.life.reduced_motion = true
	b.life._process(0.2)
	b.life.reduced_motion = false
	_check.call(facing == visitor.rotation.y and SaveStore.encode(b.snapshot(), b.structures) == before, "reduced motion freezes the gathering and decorative routines preserve the city")
	b.gridmap.set_cell_item(Vector3i(3, 0, 1), GridMap.INVALID_CELL_ITEM)
	b._rebuild_economy()
	b.changed.emit()
	_check.call(traffic.cars.is_empty() and b.life._gathering.get_child_count() == 0, "loss of water removes unsupported illustrative activity immediately")
	b.gridmap.set_cell_item(Vector3i(3, 0, 1), 16)
	b.gridmap.set_cell_item(Vector3i(-1, 0, 1), 16)
	b.gridmap.set_cell_item(Vector3i(2, 0, 0), GridMap.INVALID_CELL_ITEM)
	b._rebuild_economy()
	var updated_routes_valid: bool = not traffic.cars.is_empty()
	for entry: Dictionary in traffic.cars:
		for point: Vector3 in entry.route:
			updated_routes_valid = updated_routes_valid and b.economy.connected_roads.has(Vector2i(roundi(point.x + 0.08), roundi(point.z + 0.08)))
	_check.call(updated_routes_valid, "road edits replace stale car routes before another frame")
	var quiet: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	for i: int in range(10):
		traffic._process(0.1)
	_check.call(SaveStore.encode(b.snapshot(), b.structures) == quiet, "recomputed routes remain a visual layer after repeated movement")
	await runner.get_tree().process_frame


func _ui_and_audio(game: Node3D, runner: Node) -> void:
	var b: Node3D = game.builder
	b.cancel_selection()
	game._action("neighborhood")
	game._action("services")
	_check.call(not game.hud._project_panel.visible and game.hud._service_panel.visible, "service map closes the optional project card")
	game._action("neighborhood")
	_check.call(game.hud._project_panel.visible and not game.service_overlay.visible, "project card closes service overlays")
	game.hud.open_category(4)
	_check.call(not game.hud._project_panel.visible, "catalog closes the project card")
	game.hud.close_catalog()
	game._action("neighborhood")
	game.hud.set_scenic(true)
	_check.call(not game.hud._project_panel.visible, "scenic view hides the project card")
	game.hud.set_scenic(false)
	game._action("neighborhood")
	for size: Vector2i in preload("res://tests/mobile_sizes.gd").MOBILE_SIZES:
		runner.get_tree().root.size = size
		await runner.get_tree().process_frame
		await runner.get_tree().process_frame
		var viewport: Rect2 = game.hud.get_viewport().get_visible_rect()
		_check.call(viewport.encloses(game.hud._project_panel.get_global_rect()) and game.hud._project_panel.get_global_rect().encloses(game.hud._project_action.get_global_rect()), "project card and action fit %s" % size)
		_check.call(viewport.encloses(game.hud._dock_panel.get_global_rect()), "expanded city toolbar fits %s" % size)
	game._open_menu()
	_check.call(not game.hud._project_panel.visible and _ambience_quiet(game), "menu closes the project and pauses ambience")
	game._action("neighborhood")
	_check.call(not game.hud._project_panel.visible, "project action cannot open behind the menu")
	for size: Vector2i in preload("res://tests/mobile_sizes.gd").MOBILE_SIZES:
		runner.get_tree().root.size = size
		await runner.get_tree().process_frame
		await runner.get_tree().process_frame
		_check.call(game.hud.get_viewport().get_visible_rect().encloses(game.hud._menu_card.get_global_rect()), "menu including sound option fits %s" % size)
	game.hud._sound_toggle.set_pressed_no_signal(false)
	game._action("toggle_sound")
	var preferences := ConfigFile.new()
	preferences.load(game._preferences_path())
	_check.call(not Audio.enabled and not preferences.get_value("audio", "enabled", true), "sound toggle persists its disabled state independently of city saves")
	game.hud._motion_toggle.set_pressed_no_signal(true)
	game._action("toggle_motion")
	preferences.load(game._preferences_path())
	_check.call(not preferences.get_value("audio", "enabled", true) and preferences.get_value("accessibility", "reduced_motion", false), "motion preference update preserves the sound setting")
	game._start()
	_check.call(_ambience_quiet(game), "resume respects the saved sound mute")
	Audio.queue.append({"path": "res://sounds/placement-a.ogg", "volume": -20.0, "pitch": 1.0})
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check.call(Audio.suspended and Audio.queue.is_empty() and _ambience_quiet(game), "background drops queued audio and suspends ambience")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check.call(not Audio.suspended and Audio.queue.is_empty(), "resume never replays background sound requests")
	_check.call(Audio.available.size() == Audio.num_players and Audio.available.size() == Audio._players.size(), "clearing audio restores each player exactly once")
	for event: String in Audio.CUES:
		_check.call(ResourceLoader.exists("res://" + str(Audio.CUES[event].path)), "feedback sound exists: " + event)
	game.hud._sound_toggle.set_pressed_no_signal(true)
	game._action("toggle_sound")
	b.feedback.reduced_motion = false
	b.life.reduced_motion = false
	game._open_menu()
	game._start()
	_check.call(Audio.enabled and not game.get_node("AudioStreamPlayer").stream_paused, "enabled sound resumes ambience with active play")


func _ambience_quiet(game: Node3D) -> bool:
	var player: AudioStreamPlayer = game.get_node("AudioStreamPlayer")
	return not player.playing or player.stream_paused


func _put(map: DataMap, point: Vector2i, item: int) -> void:
	for existing: DataStructure in map.structures:
		if existing.position == point:
			existing.structure = item
			return
	var cell := DataStructure.new()
	cell.position = point
	cell.structure = item
	map.structures.append(cell)
