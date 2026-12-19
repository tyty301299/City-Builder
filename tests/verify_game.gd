extends Node

var passed: int = 0
var failed: int = 0


func _ready() -> void:
	_frame_statistics()
	_gestures()
	var game := preload("res://scenes/main.tscn").instantiate()
	var builder: Node3D = game.get_node("Builder")
	var directory: String = ProjectSettings.globalize_path("res://build/test-data/run-%d" % Time.get_ticks_usec())
	builder.save_path = directory.path_join("city.json")
	add_child(game)
	await get_tree().process_frame
	check(game.get_node("MenuShowcase").get_used_cells().size() > 0 and builder.gridmap.get_used_cells().is_empty(), "menu city is a separate visual backdrop, not the player's map")
	check(not builder._dirty and is_zero_approx(builder._save_debounce.time_left), "menu backdrop never schedules a player save")
	await _layout(game.get_node("CanvasLayer"))
	_ux_flow(game)
	var preview_id: int = builder.selector_container.get_child(0).get_instance_id()
	for i: int in range(6):
		await get_tree().process_frame
	check(builder.selector_container.get_child(0).get_instance_id() == preview_id, "idle frames keep the preview instance")
	builder.select_structure(7)
	builder.has_selection = true
	builder.selected_cell = Vector3i.ZERO
	builder.map.cash = 0
	builder.confirm_selection()
	check(builder.gridmap.get_used_cells().is_empty() and builder.map.cash == 0, "insufficient funds leave both map and cash untouched")
	builder.map.cash = 10000
	builder.selected_cell = Vector3i(16, 0, 0)
	builder.confirm_selection()
	check(builder.gridmap.get_used_cells().is_empty(), "outside plot cannot be built")
	builder.selected_cell = Vector3i.ZERO
	builder.rotate_selection()
	builder.confirm_selection()
	var expected_cash: int = 10000 - builder.structures[7].price
	check(builder.gridmap.get_used_cells().size() == 1 and builder.map.cash == expected_cash, "confirmed build places one cell and charges once")
	builder.confirm_selection()
	check(builder.map.cash == expected_cash and builder.gridmap.get_used_cells().size() == 1, "double confirmation cannot charge or overwrite occupied cell")
	check(builder.save_city(true) == OK, "save writes a valid city")
	var first_orientation: int = builder.gridmap.get_cell_item_orientation(Vector3i.ZERO)
	builder.set_mode(builder.Mode.DEMOLISH)
	builder.confirm_selection()
	check(builder.gridmap.get_used_cells().is_empty(), "sell removes the structure")
	check(builder.map.cash == expected_cash + BuildRules.refund(builder.structures[7].price), "sell gives half-price refund")
	check(builder.load_city(), "valid save restores city")
	check(builder.map.cash == expected_cash and builder.gridmap.get_cell_item_orientation(Vector3i.ZERO) == first_orientation, "cash and orientation survive reload")
	var valid_path: String = builder.save_path
	builder.save_path = directory.path_join("missing.json")
	check(not builder.load_city(), "missing save reports failure")
	check(builder.map.cash == expected_cash and builder.gridmap.get_used_cells().size() == 1, "failed load preserves active city")
	builder.save_path = valid_path
	var encoded: Dictionary = SaveStore.encode(builder.snapshot(), builder.structures)
	_invalid_saves(encoded, builder.structures)
	_economy(builder.structures)
	_guided_campaign(builder.structures)
	_guided_campaign(builder.structures, 0)
	await _living_city(builder)
	builder.map.cash = 9000
	check(builder.save_city(true) == OK, "second save succeeds")
	builder.map.cash = 8000
	check(builder.save_city(true) == OK, "third save replaces an existing file")
	check(builder.load_city() and builder.map.cash == 8000, "reload sees latest save instead of cached resources")
	var corrupt := FileAccess.open(valid_path, FileAccess.WRITE)
	corrupt.store_string("{broken")
	corrupt.close()
	check(builder.load_city() and builder.map.cash == 9000, "corrupt primary recovers last valid backup")
	# Catalog order can change without changing the building identity in a save.
	var reversed: Array[Structure] = builder.structures.duplicate()
	reversed.reverse()
	var restored: DataMap = SaveStore.decode(encoded, reversed)
	check(restored != null and reversed[restored.structures[0].structure].resource_path == builder.structures[7].resource_path, "stable resource IDs survive catalog reordering")
	_camera_timing(game.get_node("View"))
	game._start()
	game._open_menu()
	var paused_cycle: int = builder.map.cycle_seconds
	builder._process(5.0)
	check(builder.map.cycle_seconds == paused_cycle and not builder.simulation_enabled, "menu pauses simulation")
	game._start()
	check(builder.simulation_enabled and builder.input_enabled, "resume enables simulation and world input")
	game._notification(NOTIFICATION_APPLICATION_PAUSED)
	check(not builder.simulation_enabled and not builder.input_enabled, "background pauses simulation and input")
	game._notification(NOTIFICATION_APPLICATION_RESUMED)
	check(builder.simulation_enabled and builder.input_enabled, "foreground restores active game without offline accrual")
	game._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game._menu_open and not builder.simulation_enabled and not builder.input_enabled, "Android Back opens menu and pauses the city")
	game._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game._menu_open and not builder.simulation_enabled, "Android Back in the menu keeps the city paused")
	game._start()
	builder.simulation_enabled = false
	# Failures to write must not pretend to succeed or mutate the city.
	var blocked_path: String = directory.path_join("not-a-directory")
	var blocker := FileAccess.open(blocked_path, FileAccess.WRITE)
	blocker.store_string("occupied")
	blocker.close()
	check(SaveStore.write(blocked_path.path_join("city.json"), builder.snapshot(), builder.structures) != OK, "write failure is reported")
	_medals(builder.structures)
	_recovery_budget(builder.structures)
	await _scenario_flow(game)
	await _build_tools(game)
	builder.load_sample()
	check(not builder.gridmap.get_used_cells().is_empty(), "bundled sample fits plot and loads")
	builder._dirty = false
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await SandboxChecks.new().run(self)
	await DevelopmentChecks.new().run(self)
	await ServiceViewChecks.new().run(self)
	await LifeStageChecks.new().run(self)
	await SessionChecks.new().run(self)
	await preload("res://tests/home_hint_checks.gd").new().run(self)
	await InteractionChecks.new().run(self)
	await InvestmentChecks.new().run(self)
	await GrowthChoiceChecks.new().run(self)
	await GuideRoadChecks.new().run(self)
	await SceneryChecks.new().run(self)
	await LifeFeelChecks.new().run(self)
	await TerrainChecks.new().run(self)
	await TerrainBuildChecks.new().run(self)
	await TerrainLifeChecks.new().run(self)
	await TerrainToolsChecks.new().run(self)
	await ModernLookChecks.new().run(self)
	await WorldTimeChecks.new().run(self)
	await PremiumUIChecks.new().run(self)
	await LandmarkChecks.new().run(self)
	print("CITY CHECKS: %d passed, %d failed" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


func _frame_statistics() -> void:
	var stats = preload("res://tests/frame_statistics.gd")
	check(stats.summarize([]).is_empty(), "empty benchmark samples cannot produce fabricated timings")
	var values: Array[float] = []
	for value: int in range(100, 0, -1):
		values.append(float(value))
	var report: Dictionary = stats.summarize(values)
	check(report.p50_ms == 50.0 and report.p95_ms == 95.0 and report.p99_ms == 99.0, "timing percentiles use nearest rank even for unsorted input")
	check(report.mean_ms == 50.5 and report.max_ms == 100.0 and report.samples == 100, "timing summary retains outliers in mean and maximum")
	check(report.over_33_33_ms == 67 and values[0] == 100.0, "frame budget count is exact and sorting does not mutate raw evidence")
	var singleton: Array[float] = [40.0]
	var one: Dictionary = stats.summarize(singleton)
	check(one.p50_ms == 40.0 and one.p99_ms == 40.0 and one.over_33_33_ms == 1, "one timing sample has valid percentile indices")


func _invalid_saves(encoded: Dictionary, catalog: Array[Structure]) -> void:
	for entry: Array in [["cash", -1], ["cash", "100"], ["cash", 1.5], ["schema_version", 99], ["cells", {}], ["cycle_seconds", 10], ["stable_cycles", 4], ["shortage_seconds", -1], ["completed_objectives", ["missing"]], ["seen_stories", ["town_complete"]], ["population", -5], ["peak_population", "bad"]]:
		var document: Dictionary = encoded.duplicate(true)
		document[entry[0]] = entry[1]
		check(SaveStore.decode(document, catalog) == null, "invalid field rejected: %s=%s" % entry)
	for entry: Array in [["id", "missing-building"], ["orientation", 24], ["x", 500], ["z", 0.5]]:
		var document: Dictionary = encoded.duplicate(true)
		document["cells"][0][entry[0]] = entry[1]
		check(SaveStore.decode(document, catalog) == null, "invalid cell rejected: %s=%s" % entry)
	var duplicate: Dictionary = encoded.duplicate(true)
	duplicate["cells"].append(duplicate["cells"][0].duplicate())
	check(SaveStore.decode(duplicate, catalog) == null, "duplicate cells rejected")
	check(SaveStore.decode(null, catalog) == null, "invalid JSON rejected")


func _build_tools(game: Node3D) -> void:
	var builder: Node3D = game.builder
	var view: Node3D = game.view
	var hud: CanvasLayer = game.hud
	var state := DataMap.new()
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		state.completed_objectives.append(str(objective.id))
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		state.seen_stories.append(str(story.id))
	state.peak_population = 500
	builder._apply_map(state)
	game._start()
	builder.simulation_enabled = false
	var path: Array[Vector2i] = CityBuildTools.road_path(Vector2i(-16, -16), Vector2i(15, 15))
	check(path.size() == 63 and path[31] == Vector2i(15, -16), "road route covers plot diagonally with bounded orthogonal segments")
	check(CityBuildTools.road_path(Vector2i(-16, -16), Vector2i(15, 15), false)[31] == Vector2i(-16, 15), "alternate bend changes route without diagonal gaps")
	check(CityBuildTools.road_path(Vector2i.ZERO, Vector2i(1000000, 2)).is_empty(), "far outside route is rejected before allocation")
	for mask: int in range(16):
		var topology := DataMap.new()
		for direction: int in range(4):
			if mask & (1 << direction):
				_add_cell(topology, CityBuildTools.DIRECTIONS[direction], 0)
		var center_path: Array[Vector2i] = [Vector2i.ZERO]
		var topology_plan: Dictionary = CityBuildTools.road_plan(topology, builder.structures, center_path)
		var actual: int = -1
		for update: Dictionary in topology_plan.updates:
			if update.cell == Vector2i.ZERO:
				var shape: String = builder.structures[int(update.item)].resource_path.get_file().get_basename()
				var base_mask: int = CityBuildTools.ROAD_SHAPES[shape]
				var basis := Basis(Vector3.UP, float(update.turn) * PI / 2)
				actual = 0
				for i: int in range(4):
					if base_mask & (1 << i):
						var vector := Vector3(CityBuildTools.DIRECTIONS[i].x, 0, CityBuildTools.DIRECTIONS[i].y)
						vector = basis * vector
						actual |= 1 << CityBuildTools.DIRECTIONS.find(Vector2i(roundi(vector.x), roundi(vector.z)))
		var wanted: int = 10 if mask in [0, 2, 8] else (5 if mask in [1, 4] else mask)
		check(actual == wanted, "road mesh and world rotation match neighbor mask %d" % mask)
	hud.open_category(0)
	check(hud._draw_road.visible, "road category exposes an explicit draw tool")
	hud._draw_road.pressed.emit()
	check(builder.mode == builder.Mode.ROAD and view.road_drawing and not hud._rotate.disabled, "road tool routes single-pointer input to drawing")
	var before: Dictionary = SaveStore.encode(builder.snapshot(), builder.structures)
	builder.preview_road(Vector2i.ZERO, Vector2i(3, 2))
	check(builder.road_plan().new_cells.size() == 6 and builder.road_plan().cost == 150 and hud._confirm.text == "Xây · $150", "road preview counts the whole route and shows one total price")
	check(SaveStore.encode(builder.snapshot(), builder.structures) == before and not builder._dirty, "preview does not mutate the map, money, campaign or save scheduling")
	await _tool_layout(hud, "road")
	builder.confirm_selection()
	check(builder.gridmap.get_used_cells().size() == 6 and builder.map.cash == 9850, "road confirmation commits all six tiles and charges once")
	var corner: Vector3i = Vector3i(3, 0, 0)
	check(builder.structures[builder.gridmap.get_cell_item(corner)].resource_path.ends_with("road-corner.tres"), "road bend uses the corner mesh")
	var corner_basis: Basis = builder.gridmap.get_basis_with_orthogonal_index(builder.gridmap.get_cell_item_orientation(corner))
	check((corner_basis * Vector3.LEFT).is_equal_approx(Vector3.LEFT) and (corner_basis * Vector3.BACK).is_equal_approx(Vector3.BACK), "corner model matches its west and south neighbors")
	builder.confirm_selection()
	check(builder.map.cash == 9850 and builder.gridmap.get_used_cells().size() == 6, "double confirm cannot repeat the road transaction")
	builder.preview_road(Vector2i(2, -2), Vector2i(2, 2))
	check(builder.road_plan().cost == 100 and builder.road_plan().new_cells.size() == 4, "crossing an existing road charges only new cells")
	builder.confirm_selection()
	check(builder.gridmap.get_cell_item(Vector3i(2, 0, 0)) == 4 and builder.map.cash == 9750, "crossing joins the existing road as a four-way intersection")
	# Obstructions and affordability reject the entire edit, never a prefix.
	builder.gridmap.set_cell_item(Vector3i(5, 0, 0), 7)
	builder._rebuild_economy()
	before = SaveStore.encode(builder.snapshot(), builder.structures)
	builder.preview_road(Vector2i(4, 0), Vector2i(7, 0))
	check(not builder.selection_error().is_empty() and hud._confirm.disabled, "obstructed route disables the transaction")
	check(builder.road_plan().new_cells.size() == 3 and builder.road_plan().cost == 75, "blocked preview still reports all empty cells and their full cost")
	builder.confirm_selection()
	check(SaveStore.encode(builder.snapshot(), builder.structures) == before, "blocked road never builds its unblocked prefix or spends money")
	builder.map.cash = 24
	builder.preview_road(Vector2i(10, 10), Vector2i(12, 10))
	builder.confirm_selection()
	check(builder.map.cash == 24 and builder.gridmap.get_cell_item(Vector3i(10, 0, 10)) == -1, "insufficient funds reject the entire road")
	builder.map.cash = 9750
	builder.preview_road(Vector2i(15, 0), Vector2i(16, 0))
	check(builder.selection_error().contains("ngoài"), "outside endpoint stays invalid rather than silently shortening the route")
	builder.cancel_selection()
	check(builder.road_cells.is_empty() and builder._road_ghosts.all(func(ghost: MeshInstance3D) -> bool: return not ghost.visible), "cancel clears all road ghosts without editing the city")
	# Existing lightpost roads retain their price/model when a route touches them.
	var styled := DataMap.new()
	_add_cell(styled, Vector2i.ZERO, 1)
	var styled_plan: Dictionary = CityBuildTools.road_plan(styled, builder.structures, CityBuildTools.road_path(Vector2i.ZERO, Vector2i(0, 1)))
	check(styled_plan.cost == 25 and styled_plan.updates.all(func(update: Dictionary) -> bool: return update.cell != Vector2i.ZERO), "automatic joining preserves existing decorative road value")
	# Moving holds the original until a valid explicit confirmation.
	builder.selected_cell = Vector3i(5, 0, 0)
	builder.has_selection = true
	builder._update_selector()
	builder.selection_changed.emit()
	check(hud._move.visible, "inspecting a structure exposes move")
	var visibility_changes: Array[int] = [0]
	var count_visibility: Callable = func() -> void: visibility_changes[0] += 1
	hud._move.visibility_changed.connect(count_visibility)
	hud._context.visibility_changed.connect(count_visibility)
	game._refresh()
	game._refresh()
	check(visibility_changes[0] == 0 and hud._move.visible, "economy refresh preserves inspection controls without canceling an in-flight button press")
	hud._move.visibility_changed.disconnect(count_visibility)
	hud._context.visibility_changed.disconnect(count_visibility)
	builder.gridmap.set_cell_item(builder.selected_cell, 7, builder.gridmap.get_orthogonal_index_from_basis(Basis(Vector3.UP, PI / 2)))
	var original_orientation: int = builder.gridmap.get_cell_item_orientation(builder.selected_cell)
	hud._move.pressed.emit()
	check(builder.mode == builder.Mode.MOVE and not builder.has_selection and builder.gridmap.get_cell_item(Vector3i(5, 0, 0)) == 7, "starting move keeps the original structure on the map")
	builder.selected_cell = Vector3i(2, 0, 0)
	builder.has_selection = true
	builder.confirm_selection()
	check(builder.gridmap.get_cell_item(Vector3i(5, 0, 0)) == 7 and builder.gridmap.get_cell_item(Vector3i(2, 0, 0)) == 4, "occupied move target preserves both structures")
	builder.selected_cell = Vector3i(16, 0, 0)
	builder.confirm_selection()
	check(builder.gridmap.get_cell_item(Vector3i(5, 0, 0)) == 7, "outside move target leaves source intact")
	builder.selected_cell = Vector3i(6, 0, 0)
	check(builder.selection_error().is_empty(), "free move accepts an empty cell without charging construction price")
	var unchanged: Dictionary = SaveStore.encode(builder.snapshot(), builder.structures)
	check(builder.placement_advice().begins_with("Miễn phí") and unchanged == SaveStore.encode(builder.snapshot(), builder.structures), "projecting move services is informative without altering the live city")
	builder.selection_changed.emit()
	await _tool_layout(hud, "move")
	check(builder.save_city(true) == OK, "save during move succeeds using committed map")
	var pending_save: DataMap = SaveStore.read_file(builder.save_path, builder.structures)
	check(pending_save.structures.any(func(cell: DataStructure) -> bool: return cell.position == Vector2i(5, 0)) and not pending_save.structures.any(func(cell: DataStructure) -> bool: return cell.position == Vector2i(6, 0)), "autosave during preview stores original rather than moving or duplicating it")
	builder.rotate_selection()
	check(builder.gridmap.get_cell_item_orientation(Vector3i(5, 0, 0)) == original_orientation, "rotating the move preview leaves source rotation untouched")
	builder.cancel_selection()
	check(builder.gridmap.get_cell_item(Vector3i(5, 0, 0)) == 7 and builder.map.cash == 9750 and builder.gridmap.get_cell_item_orientation(Vector3i(5, 0, 0)) == original_orientation, "move cancellation preserves source, rotation and money")
	builder.select_structure(7)
	check(not builder._move_preview and not builder.selector_container.get_child(0) is MeshInstance3D, "building the same item after a canceled move restores the normal model preview")
	builder.cancel_selection()
	builder.selected_cell = Vector3i(5, 0, 0)
	builder.has_selection = true
	builder.begin_move()
	builder.selected_cell = Vector3i(6, 0, 0)
	builder.has_selection = true
	builder.confirm_selection()
	check(builder.gridmap.get_cell_item(Vector3i(5, 0, 0)) == -1 and builder.gridmap.get_cell_item(Vector3i(6, 0, 0)) == 7 and builder.map.cash == 9750, "valid move transfers one structure without selling or charging")
	check(builder.gridmap.get_cell_item_orientation(Vector3i(6, 0, 0)) == original_orientation, "move keeps source rotation unless explicitly rotated")
	builder.confirm_selection()
	check(builder.gridmap.get_used_cells().size() == 11 and builder.map.cash == 9750, "double confirm after move cannot duplicate or charge")
	check(builder.save_city(true) == OK and builder.load_city() and builder.gridmap.get_cell_item(Vector3i(6, 0, 0)) == 7 and builder.gridmap.get_cell_item(Vector3i(5, 0, 0)) == -1, "committed move survives save and reload")
	builder.gridmap.set_cell_item(Vector3i.ZERO, 4)
	builder.selected_cell = Vector3i.ZERO
	builder.has_selection = true
	builder.begin_move()
	check(builder.mode == builder.Mode.VIEW and builder.gridmap.get_cell_item(Vector3i.ZERO) >= 0, "central entrance cannot be moved even after road reshaping")
	builder.set_mode(builder.Mode.DEMOLISH)
	check(not builder.selection_error().is_empty(), "central entrance remains protected from sale after auto joining")
	builder.cancel_selection()
	# Interruptions and gesture ownership cannot commit an edit.
	builder.begin_road()
	view._press_pointer(0, Vector2(640, 340))
	check(builder._road_started and view._drawing_pointer == 0, "world press starts a road preview")
	var camera_before: Vector3 = view.camera_position
	view._drag_pointer(0, Vector2(680, 340))
	check(view.camera_position == camera_before, "drawing a road never pans the camera with the same finger")
	view._press_pointer(1, Vector2(800, 340))
	check(not builder._road_started and view._drawing_pointer == -2, "adding a second finger cancels drawing before pinch or pan")
	view._drag_pointer(1, Vector2(840, 350))
	check(view.camera_position != camera_before, "two-finger movement pans the camera while road tool is active")
	view._release_pointer(1, Vector2(840, 350))
	view._release_pointer(0, Vector2(680, 340))
	check(not builder._road_started, "pinch releases cannot become road taps")
	view._press_pointer(0, Vector2(640, 340))
	view._discard_pointer(0)
	check(not builder._road_started and view.gesture.points.is_empty(), "release consumed by UI cancels the active road stroke")
	view._press_pointer(0, Vector2(640, 340))
	view._drag_pointer(0, Vector2(680, 340))
	view._release_pointer(0, Vector2(680, 340))
	view._discard_pointer(0)
	check(builder._road_started and view.gesture.points.is_empty() and builder.map.cash == 9750, "normal road release keeps the preview for explicit confirmation without spending")
	builder.preview_road(Vector2i(10, 10), Vector2i(12, 10))
	before = SaveStore.encode(builder.snapshot(), builder.structures)
	game._notification(NOTIFICATION_APPLICATION_PAUSED)
	check(builder.mode == builder.Mode.VIEW and builder.road_cells.is_empty() and SaveStore.encode(builder.snapshot(), builder.structures) == before, "background cancels road preview without committing it")
	game._notification(NOTIFICATION_APPLICATION_RESUMED)
	builder.simulation_enabled = false
	builder.selected_cell = Vector3i(6, 0, 0)
	builder.has_selection = true
	builder.begin_move()
	builder.selected_cell = Vector3i(8, 0, 0)
	builder.has_selection = true
	builder.gridmap.set_cell_item(Vector3i(6, 0, 0), 8)
	builder.confirm_selection()
	check(builder.gridmap.get_cell_item(Vector3i(6, 0, 0)) == 8 and builder.gridmap.get_cell_item(Vector3i(8, 0, 0)) == -1, "source changed during move is rejected without replacing another structure")
	builder.gridmap.set_cell_item(Vector3i(6, 0, 0), 7, original_orientation)
	game._open_menu()
	check(builder.mode == builder.Mode.VIEW and builder.gridmap.get_cell_item(Vector3i(6, 0, 0)) == 7 and builder.gridmap.get_cell_item(Vector3i(8, 0, 0)) == -1, "opening menu cancels unconfirmed move and keeps the original")
	await get_tree().process_frame


func _tool_layout(hud: CanvasLayer, tool: String) -> void:
	var previous_size: Vector2i = get_tree().root.size
	for size: Vector2i in preload("res://tests/mobile_sizes.gd").MOBILE_SIZES:
		get_tree().root.size = size
		await get_tree().process_frame
		await get_tree().process_frame
		check(hud.get_viewport().get_visible_rect().encloses(hud._context.get_global_rect()) and hud._context.get_global_rect().encloses(hud._confirm.get_global_rect()), "%s controls and confirmation fit landscape %s" % [tool, size])
	get_tree().root.size = previous_size
	await get_tree().process_frame


func _gestures() -> void:
	var gesture := MapGesture.new()
	gesture.press(0, Vector2(100, 100))
	check(gesture.release(0, Vector2(103, 101)), "short pointer motion is a tap")
	gesture.press(0, Vector2(100, 100))
	check(gesture.drag(0, Vector2(150, 100)).has("from"), "one finger drag pans")
	check(not gesture.release(0, Vector2(150, 100)), "camera drag cannot turn into a tap")
	gesture.press(0, Vector2(100, 100))
	gesture.press(1, Vector2(200, 100))
	var zoom: Dictionary = gesture.drag(1, Vector2(300, 100))
	check(is_equal_approx(float(zoom["zoom"]), 0.5), "pinch computes distance ratio")
	check(not gesture.release(1, Vector2(300, 100)), "first pinch release cannot tap")
	check(not gesture.release(0, Vector2(100, 100)), "remaining pinch finger cannot tap")
	check(gesture.drag(42, Vector2.ZERO).is_empty() and not gesture.release(42, Vector2.ZERO), "pointers started over UI are ignored")
	gesture.press(0, Vector2.ZERO)
	gesture.reset()
	check(gesture.points.is_empty() and not gesture.release(0, Vector2.ZERO), "background/focus reset cancels gestures")


func _camera_timing(view: Node3D) -> void:
	var processing: bool = view.is_processing()
	view.set_process(false)
	view.input_enabled = true
	view.camera_position = Vector3.ZERO
	Input.action_press("camera_right")
	for i: int in range(30):
		view._process(1.0 / 30.0)
	var at_30: Vector3 = view.camera_position
	view.camera_position = Vector3.ZERO
	for i: int in range(120):
		view._process(1.0 / 120.0)
	Input.action_release("camera_right")
	check(at_30.distance_to(view.camera_position) < 0.001, "camera travels the same distance at 30 and 120 FPS")
	view.position = Vector3.ZERO
	view.camera.position.z = 42.0
	var size: Vector2 = view.get_viewport().get_visible_rect().size
	var start := size * Vector2(0.64, 0.55)
	var finish := size * Vector2(0.67, 0.59)
	var ground := Plane(Vector3.UP, 0.0)
	var anchor: Vector3 = ground.intersects_ray(view.camera.project_ray_origin(start), view.camera.project_ray_normal(start))
	view._apply_gesture({"from": start, "to": finish, "zoom": 0.8})
	check(view.camera.unproject_position(anchor).distance_to(finish) < 0.5, "off-center pinch keeps the ground under the moving midpoint immediately")
	view.gesture.press(0, start)
	var old_point: Dictionary = view.gesture.points[0]
	view.gesture.release(0, start)
	view.gesture.press(0, start)
	view._discard_released(0, old_point)
	check(view.gesture.points.has(0), "stale touch release cannot erase a new press with the same index")
	view._discard_released(0, view.gesture.points[0])
	check(view.gesture.points.is_empty(), "UI-consumed release still clears the original touch")
	view._apply_gesture({"from": Vector2(640, 360), "to": Vector2(100000, 360)})
	check(absf(view.camera_position.x) <= view.PAN_LIMIT and absf(view.camera_position.z) <= view.PAN_LIMIT, "touch dragging stays within the same world bounds as keyboard movement")
	var frame: Array[Vector3i] = [Vector3i(-16, 0, -16), Vector3i(15, 0, 15)]
	view.frame_cells(frame, true)
	var viewport: Rect2 = view.get_viewport().get_visible_rect()
	check(frame.all(func(cell: Vector3i) -> bool: return viewport.has_point(view.camera.unproject_position(Vector3(cell)))), "frame city includes opposite edges of the plot")
	view.set_process(processing)


func _economy(catalog: Array[Structure]) -> void:
	var map := DataMap.new()
	for x: int in range(-8, 9):
		_add_cell(map, Vector2i(x, 0), 0)
	for x: int in range(-7, 8):
		_add_cell(map, Vector2i(x, -1), 7)
	_add_cell(map, Vector2i(-8, 1), 15)
	_add_cell(map, Vector2i(8, 1), 16)
	for x: int in [-4, 0, 4]:
		_add_cell(map, Vector2i(x, -2), 13)
	var economy := CityEconomy.new()
	economy.rebuild(map, catalog)
	check(economy.connected_houses == 15 and economy.housing_capacity == 240, "only connected houses supply housing capacity")
	check(economy.power == 200 and economy.water == 200 and economy.target_population == 200, "utilities cap city population")
	for i: int in range(40):
		_tick(map, economy)
	check(map.population == 200 and map.peak_population == 200, "population grows to available utility capacity")
	check(map.completed_objectives.has("c1_neighborhood"), "first neighborhood requires three healthy settlement cycles")
	check(str(CityScenario.next_story(map).id) == "welcome", "unseen story remains pending even when objectives complete")
	check(economy.revenue(map.population) >= economy.upkeep, "established city generates positive net income")
	_add_cell(map, Vector2i(0, 1), 11)
	_add_cell(map, Vector2i(-7, 1), 15)
	_add_cell(map, Vector2i(7, 1), 16)
	_add_cell(map, Vector2i(1, 1), 6)
	economy.rebuild(map, catalog)
	for i: int in range(100):
		_tick(map, economy)
	check(CityScenario.current(map).is_empty() and map.completed_objectives.size() == 12, "three-chapter loop completes through a served public square")
	var cash_after_quests: int = map.cash
	map.cycle_seconds = 0
	_tick(map, economy)
	check(map.cash == cash_after_quests, "completed objective rewards are not paid twice")
	map.cycle_seconds = 9
	var expected: int = map.cash + economy.revenue(map.population) - economy.upkeep
	_tick(map, economy)
	check(map.cash == expected and map.cycle_seconds == 0, "ten-second settlement charges upkeep and income once")
	var loaded: DataMap = SaveStore.decode(SaveStore.encode(map, catalog), catalog)
	check(loaded != null and loaded.population == 240 and loaded.completed_objectives.size() == 12 and loaded.peak_population == 240, "save retains population, permanent unlocks and stable objective IDs")
	var bridge: DataStructure
	for cell: DataStructure in map.structures:
		if cell.position == Vector2i(1, 0):
			bridge = cell
	map.structures.erase(bridge)
	var population_before: int = map.population
	economy.rebuild(map, catalog)
	check(economy.water == 0 and map.population == population_before, "road loss warns without instantly evicting residents")
	for i: int in range(CityEconomy.SERVICE_GRACE_SECONDS):
		economy.step(map)
	check(map.population == population_before, "service grace period preserves residents for twenty seconds")
	economy.step(map)
	check(map.population < population_before and map.population > 0, "residents leave gradually after grace expires")
	map.structures.append(bridge)
	economy.rebuild(map, catalog)
	economy.step(map)
	check(map.shortage_seconds == 0 and map.population >= population_before - ceili(population_before * 0.05), "restoring service cancels the shortage and resumes growth")
	check(map.peak_population == 240, "service loss does not relock previously unlocked buildings")
	var no_access := DataMap.new()
	for x: int in range(5, 10):
		_add_cell(no_access, Vector2i(x, 5), 0)
	_add_cell(no_access, Vector2i(5, 6), 7)
	economy.rebuild(no_access, catalog)
	CityScenario.advance(no_access, economy, false)
	check(economy.connected_houses == 0, "isolated road does not activate housing")
	check(no_access.completed_objectives.is_empty(), "five disconnected roads cannot complete the first objective")
	no_access.population = 20
	economy.rebuild(no_access, catalog)
	check(economy.happiness == 0 and economy.revenue(no_access.population) == 0, "residents awaiting departure do not report perfect happiness without any supported homes")
	_campaign_rules(catalog)
	_migrate_saves(catalog)


func _tick(map: DataMap, economy: CityEconomy) -> void:
	var settled: bool = economy.step(map)
	CityScenario.advance(map, economy, settled)


func _campaign_rules(catalog: Array[Structure]) -> void:
	var map := DataMap.new()
	var economy := CityEconomy.new()
	for x: int in range(-2, 3):
		_add_cell(map, Vector2i(x, 0), 0)
	_add_cell(map, Vector2i(-1, -1), 7)
	_add_cell(map, Vector2i(1, -1), 7)
	_add_cell(map, Vector2i(-2, 1), 15)
	_add_cell(map, Vector2i(2, 1), 16)
	_add_cell(map, Vector2i(0, -2), 13)
	_add_cell(map, Vector2i(0, 1), 11)
	map.population = 20
	economy.rebuild(map, catalog)
	var one_shop: int = economy.commercial_revenue(20)
	_add_cell(map, Vector2i(1, 1), 11)
	economy.rebuild(map, catalog)
	check(one_shop == 7 and economy.commercial_revenue(20) == one_shop, "extra shops cannot create demand beyond resident spending")
	check(economy.commercial_revenue(0) == 0, "no residents means no commercial revenue")
	check(CityEconomy.park_covers(Vector2i.ZERO, Vector2i(2, 1)) and not CityEconomy.park_covers(Vector2i.ZERO, Vector2i(2, 2)), "park preview and rules use the same Manhattan radius")
	CityScenario.advance(map, economy, false)
	check(map.completed_objectives.size() == 5, "ready objectives advance once to neighborhood stability")
	map.population = 50
	economy.target_population = 64
	economy.happiness = 95
	economy.upkeep = 20
	CityScenario.advance(map, economy, false)
	check(map.stable_cycles == 0, "instant positive income cannot complete a stability objective")
	CityScenario.advance(map, economy, true)
	CityScenario.advance(map, economy, true)
	check(map.stable_cycles == 2 and not map.completed_objectives.has("c1_neighborhood"), "two healthy cycles do not finish the chapter")
	var roundtrip: DataMap = SaveStore.decode(SaveStore.encode(map, catalog), catalog)
	check(roundtrip != null and roundtrip.stable_cycles == 2, "partial stability survives save and reload")
	economy.water = 0
	economy.target_population = 0
	CityScenario.validate_stability(map, economy)
	check(map.stable_cycles == 0, "service interruption resets consecutive stability immediately")
	economy.target_population = 64
	for i: int in range(3):
		CityScenario.advance(map, economy, true)
	check(map.completed_objectives.has("c1_neighborhood"), "three new healthy cycles complete the first chapter")
	var pending: Dictionary = CityScenario.next_story(map)
	check(not CityScenario.acknowledge(map, "town_complete"), "cannot acknowledge a locked or out-of-order story")
	check(CityScenario.acknowledge(map, str(pending.id)), "pending story can be acknowledged")
	check(not CityScenario.acknowledge(map, str(pending.id)), "story acknowledgement is idempotent")
	var seen: DataMap = SaveStore.decode(SaveStore.encode(map, catalog), catalog)
	check(seen != null and not seen.seen_stories.is_empty() and str(CityScenario.next_story(seen).id) != str(pending.id), "seen stories do not replay after reload")


func _migrate_saves(catalog: Array[Structure]) -> void:
	var original: Dictionary = SaveStore.encode(DataMap.new(), catalog)
	for step: int in range(8):
		var legacy: Dictionary = original.duplicate(true)
		legacy["schema_version"] = 1
		legacy["quest_step"] = step
		legacy["cash"] = 1234
		var migrated: DataMap = SaveStore.decode(legacy, catalog)
		check(migrated != null and migrated.cash == 1234 and migrated.completed_objectives.size() == [0, 1, 2, 4, 5, 6, 9, 12][step], "v1 milestone %d migrates without paying duplicate rewards" % step)
		check(migrated != null and SaveStore.decode(SaveStore.encode(migrated, catalog), catalog) != null, "migrated milestone %d round-trips in the current schema" % step)
	var malformed: Dictionary = original.duplicate(true)
	malformed["schema_version"] = 1
	malformed["quest_step"] = 8
	check(SaveStore.decode(malformed, catalog) == null, "out-of-range legacy milestone is rejected")
	var duplicate: Dictionary = original.duplicate(true)
	duplicate["seen_stories"] = ["welcome", "welcome"]
	check(SaveStore.decode(duplicate, catalog) == null, "duplicate story IDs are rejected")


func _add_cell(map: DataMap, position: Vector2i, structure: int) -> void:
	var cell := DataStructure.new()
	cell.position = position
	cell.structure = structure
	map.structures.append(cell)


func _layout(hud: CanvasLayer) -> void:
	var window := get_tree().root
	var previous_size: Vector2i = window.size
	for size: Vector2i in preload("res://tests/mobile_sizes.gd").MOBILE_SIZES:
		window.size = size
		await get_tree().process_frame
		await get_tree().process_frame
		var viewport: Rect2 = hud.get_viewport().get_visible_rect()
		var safe: Control = hud._safe
		var top: Control = safe.get_node("Top")
		var bottom: Control = safe.get_node("Bottom")
		check(viewport.encloses(top.get_global_rect()) and viewport.encloses(bottom.get_global_rect()), "HUD panels fit landscape viewport %s" % size)
		check(top.get_global_rect().end.y < bottom.get_global_rect().position.y, "HUD leaves visible world space %s" % size)
		var camera: Control = safe.get_node("CameraControls")
		var mission: Control = safe.get_node("Mission")
		check(viewport.encloses(camera.get_global_rect()) and viewport.encloses(mission.get_global_rect()), "camera and mission stay inside viewport %s" % size)
		check(mission.get_global_rect().encloses(hud._mission_progress.get_global_rect()), "compact mission content fits its card %s" % size)
		check(mission.size.y <= 140.0, "mission leaves the map clear instead of a large side panel %s" % size)
		var covered: float = mission.size.x * mission.size.y + camera.size.x * camera.size.y + hud._dock_panel.size.x * hud._dock_panel.size.y
		for child: Control in top.get_children():
			if child is Button:
				covered += child.size.x * child.size.y
		check(covered < viewport.get_area() * 0.3, "exploration HUD leaves at least seventy percent of map area uncovered %s" % size)
		check(viewport.encloses(hud._menu_card.get_global_rect()), "menu card fits landscape viewport %s" % size)
		check(top.get_global_rect().end.y <= mission.get_global_rect().position.y, "header does not overlap mission %s" % size)
	window.size = previous_size
	await get_tree().process_frame


func _ux_flow(game: Node3D) -> void:
	var builder: Node3D = game.get_node("Builder")
	var hud: CanvasLayer = game.get_node("CanvasLayer")
	game._start()
	check(game._story_open and not builder.simulation_enabled and not builder.input_enabled, "opening story pauses simulation and world input")
	var initial_story: Dictionary = CityScenario.next_story(builder.map)
	check(str(initial_story.id) == "welcome", "new city begins with scenario context")
	game._notification(NOTIFICATION_APPLICATION_PAUSED)
	game._notification(NOTIFICATION_APPLICATION_RESUMED)
	check(not builder.simulation_enabled, "foreground does not bypass a story pause")
	game._action("story_continue")
	check(not game._story_open and builder.simulation_enabled and builder.map.seen_stories.has("welcome"), "acknowledging story commits seen state and resumes play")
	var initial_cash: int = builder.map.cash
	hud.set_scenic(true)
	check(hud._scenic_exit.visible and not hud._safe.get_node("Top").visible and not hud._safe.get_node("Bottom").visible and not hud._mission_button.visible, "scenic view hides panels and keeps an explicit way back")
	check(builder.simulation_enabled and builder.map.cash == initial_cash, "scenic view changes presentation without stopping or buying anything")
	check(not builder.life._markers.visible and not game.get_node("CityEntrance").visible, "scenic view hides floating service labels along with the HUD")
	hud._scenic_exit.pressed.emit()
	check(not hud._scenic and hud._safe.get_node("Top").visible and hud._mission_button.visible, "leaving scenic view restores exploration controls")
	check(builder.life._markers.visible and game.get_node("CityEntrance").visible, "leaving scenic view restores map warnings")
	hud._safe.get_node("Top/CityStats").pressed.emit()
	check(hud._metrics_panel.visible and not hud._mission_button.visible, "opening city details replaces the mission card instead of covering it")
	hud._hide_details()
	check(hud._mission_button.visible and not game.get_node("Ground").visible, "closing details returns to a clear exploration view without a build grid")
	hud.open_category(3)
	var visible_cards: int = 0
	for button: Button in hud._buttons:
		if button.visible:
			visible_cards += 1
	check(visible_cards == 2 and hud._buttons[15].visible and hud._buttons[16].visible, "service category shows only electricity and water")
	check(not hud._dock_panel.visible and not hud._mission_button.visible, "catalog uses one toolbar and hides competing mission guidance")
	hud._choose_structure(15)
	check(builder.index == 15 and builder.mode == builder.Mode.BUILD, "choosing a card selects the real building")
	check(game.get_node("Ground").visible, "build mode reveals the plot grid for precise placement")
	check(not hud._catalog_panel.visible and hud._context.visible, "choosing a building frees map space and shows confirmation")
	check(not hud._dock_panel.visible and not hud._mission_button.visible, "placement keeps only its contextual actions on the map")
	check(hud._confirm.disabled, "build stays disabled until a map position is selected")
	game._action("cancel")
	check(builder.mode == builder.Mode.VIEW and not builder.has_selection and not hud._context.visible, "cancel fully returns to map exploration")
	check(builder.map.cash == initial_cash and builder.gridmap.get_used_cells().is_empty(), "browse and cancel never spend money or build")
	hud._safe.get_node("Mission").pressed.emit()
	check(hud._active_category == 0 and hud._catalog_panel.visible, "first mission opens the road category")
	var shortage_map := DataMap.new()
	for i: int in range(5):
		shortage_map.completed_objectives.append(str(CityScenario.CAMPAIGN.objectives[i].id))
	var shortage := CityEconomy.new()
	shortage.housing_capacity = 16
	shortage.target_population = 0
	hud.update_metrics(shortage_map, shortage)
	hud._safe.get_node("Mission").pressed.emit()
	check(hud._active_category == 3, "growth mission points to services when utility shortage blocks residents")
	hud.close_catalog()
	check(not hud._catalog_panel.visible, "catalog can be dismissed independently")
	game._open_menu()


func _place(builder: Node3D, index: int, cell: Vector2i) -> void:
	builder.select_structure(index)
	builder.selected_cell = Vector3i(cell.x, 0, cell.y)
	builder.has_selection = true
	builder.confirm_selection()


func _scenario_flow(game: Node3D) -> void:
	var builder: Node3D = game.get_node("Builder")
	var hud: CanvasLayer = game.get_node("CanvasLayer")
	game._open_menu()
	hud._motion_toggle.button_pressed = true
	var preferences := ConfigFile.new()
	check(preferences.load(builder.save_path.get_base_dir().path_join("preferences.cfg")) == OK and bool(preferences.get_value("accessibility", "reduced_motion", false)), "reduced-motion preference persists outside the city save")
	hud._motion_toggle.button_pressed = false
	check(not builder.feedback.reduced_motion, "motion toggle re-enables visual feedback")
	await get_tree().process_frame
	await get_tree().process_frame
	check(hud.get_viewport().get_visible_rect().encloses(hud._menu_card.get_global_rect()), "in-game pause menu fits with save controls and settings")
	game._action("new_confirmed")
	check(builder.gridmap.get_used_cells().size() == 3 and game._story_open, "new city starts with three entry roads and the welcome story")
	for objective_index: int in range(CityScenario.CAMPAIGN.objectives.size()):
		var preview := DataMap.new()
		for i: int in range(objective_index):
			preview.completed_objectives.append(str(CityScenario.CAMPAIGN.objectives[i].id))
		hud.update_metrics(preview, builder.economy)
		await get_tree().process_frame
		await get_tree().process_frame
		check(hud._mission_button.get_global_rect().encloses(hud._mission_progress.get_global_rect()), "objective copy fits the compact mission card: %d" % objective_index)
	hud.update_metrics(builder.map, builder.economy)
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		hud.show_story(story)
		await get_tree().process_frame
		await get_tree().process_frame
		check(hud.get_viewport().get_visible_rect().encloses(hud._story_card.get_global_rect()), "story card fits the viewport: %s" % story.id)
	hud.show_story(CityScenario.next_story(builder.map))
	game._action("story_pause")
	check(game._menu_open and not builder.simulation_enabled, "save and pause exits the story into a paused menu")
	game._action("resume")
	check(game._story_open and hud._story_id == "welcome", "unacknowledged story remains pending on resume")
	hud._story_button.pressed.emit()
	check(not game._story_open and builder.simulation_enabled, "story button returns to active play")
	var cash_before_hint: int = builder.map.cash
	hud._mission_button.pressed.emit()
	check(builder.mode == builder.Mode.ROAD and builder.has_selection and builder.selection_error().is_empty(), "mission tap gives a valid joined road preview in the real game")
	check(builder.map.cash == cash_before_hint and builder.gridmap.get_used_cells().size() == 3, "mission preview never spends or builds before confirmation")
	check(game.view.camera_position == Vector3(builder.selected_cell), "mission preview brings its suggested location into view")
	game._action("cancel")
	_place(builder, 0, Vector2i(2, 0))
	_place(builder, 0, Vector2i(3, 0))
	_place(builder, 7, Vector2i(-1, -1))
	_place(builder, 7, Vector2i(0, -1))
	_place(builder, 15, Vector2i(-1, 1))
	_place(builder, 16, Vector2i(1, 1))
	_place(builder, 13, Vector2i(0, -2))
	_place(builder, 7, Vector2i(1, -1))
	_place(builder, 7, Vector2i(2, -1))
	for i: int in range(5):
		builder._process(1.0)
	check(builder.map.population == 20 and game._story_open and hud._story_id == "first_neighbors", "real building and simulation produce the first-neighbors story at twenty residents")
	var before: int = builder.map.population
	builder._process(1.0)
	check(builder.map.population == before, "first-neighbors presentation cannot advance simulation")
	game._action("story_continue")
	for i: int in range(40):
		builder._process(1.0)
	check(builder.map.completed_objectives.has("c1_neighborhood") and game._story_open and hud._story_id == "chapter_one", "chapter one completes from actual builds and three healthy settlements")
	check(builder.map.cash >= 0, "chapter-one route remains solvent")
	var earned_cash: int = builder.map.cash
	game._action("story_pause")
	check(builder.load_city() and builder.map.cash == earned_cash, "saving at chapter boundary keeps rewards and city intact")
	game._action("resume")
	check(hud._story_id == "chapter_one", "chapter conclusion survives save/reload until acknowledged")
	game._action("story_continue")
	check(not game._story_open and str(CityScenario.current(builder.map).id) == "c2_commerce", "chapter conclusion leads to the store project")
	game._open_menu()
	game._action("resume")
	check(not game._story_open and builder.map.cash == earned_cash, "acknowledged chapter does not replay or pay again")
	game._action("demolish")
	builder.selected_cell = Vector3i(1, 0, 1)
	builder.has_selection = true
	check(builder.sale_advice().contains("20 giây"), "selling a required utility explains the grace period before confirmation")
	builder.select_structure(13)
	builder.selected_cell = Vector3i(1, 0, -2)
	builder.has_selection = true
	builder._update_selector()
	check(builder.feedback._coverage.visible and builder.feedback._coverage.get_child_count() == 25, "park preview shows exactly the twenty-five tiles in its rule radius")
	var progression_before: int = builder.map.completed_objectives.size()
	builder.feedback.reduced_motion = true
	builder.feedback.clear_effects()
	builder.feedback.placed(Vector2i.ZERO)
	check(builder.map.completed_objectives.size() == progression_before and builder.feedback._tweens.is_empty(), "reduced motion preserves progression without creating placement animation")
	game._open_menu()


func _guided_campaign(catalog: Array[Structure], plot_tier: int = 2) -> void:
	var state := DataMap.new()
	state.plot_tier = plot_tier
	for x: int in range(-1, 2):
		_add_cell(state, Vector2i(x, 0), 0)
	var economy := CityEconomy.new()
	economy.rebuild(state, catalog)
	var before: Dictionary = SaveStore.encode(state, catalog)
	var suggestion: Dictionary = CityGuide.suggest(state, economy, catalog)
	check(suggestion.has("index") and catalog[int(suggestion.index)].kind == CityEconomy.ROAD, "first guide suggests extending the connected entry road")
	check(SaveStore.encode(state, catalog) == before, "asking for a guide never changes the city or treasury")
	var valid: bool = true
	var builds: int = 0
	for turn: int in range(1000):
		economy.rebuild(state, catalog)
		CityScenario.advance(state, economy, false)
		if CityScenario.current(state).is_empty():
			break
		suggestion = CityGuide.suggest(state, economy, catalog)
		if suggestion.has("index"):
			var index: int = int(suggestion.index)
			var position_value: Vector2i = suggestion.cell
			var occupied: bool = false
			for cell: DataStructure in state.structures:
				occupied = occupied or cell.position == position_value
			if not CityDevelopment.owns(state, position_value) or not BuildRules.placement_error(position_value, occupied, state.cash, catalog[index].price).is_empty() or state.peak_population < catalog[index].unlock_population:
				valid = false
				break
			state.cash -= catalog[index].price
			_add_cell(state, position_value, index)
			builds += 1
			economy.rebuild(state, catalog)
		_tick(state, economy)
	check(valid, "guided builds are vacant, affordable, unlocked and owned at land tier %d" % plot_tier)
	check(CityScenario.current(state).is_empty(), "guided campaign finishes all twelve objectives at land tier %d" % plot_tier)
	check(state.cash >= 0 and state.population >= 200 and builds > 10, "guided town reaches two hundred without overspending at land tier %d" % plot_tier)
	if plot_tier != 2:
		return
	for index: int in [11, 15, 16]:
		var mesh: Mesh = CityMeshBaker.bake(catalog[index].model)
		var parts: int = ModernLookChecks.scene_triangles(catalog[index].model)
		check(parts > 200 and ModernLookChecks.triangles(mesh) == parts and mesh.get_aabb().size.y > 0.5, "composite landmark preserves all parts and transforms: %d" % index)
		check(mesh.get_aabb().size.x <= 1.0 and mesh.get_aabb().size.z <= 1.0, "landmark stays inside a grid tile: %d" % index)
	check(catalog[11].model.resource_path.ends_with("modern/corner_shop.tscn") and catalog[16].model.resource_path.ends_with("modern/water_station.tscn"), "store and water models no longer share placeholder geometry")


func _living_city(builder: Node3D) -> void:
	var state := DataMap.new()
	for x: int in range(-8, 9):
		_add_cell(state, Vector2i(x, 0), 0)
	for x: int in range(-7, 8):
		_add_cell(state, Vector2i(x, -1), 7)
	_add_cell(state, Vector2i(-8, 1), 15)
	_add_cell(state, Vector2i(8, 1), 16)
	state.population = 200
	var economy := CityEconomy.new()
	economy.rebuild(state, builder.structures)
	var life := CityLife.new()
	add_child(life)
	life.configure(builder.structures, builder.gridmap.mesh_library)
	life.rebuild(state, economy)
	check(life.walkers.size() == CityLife.MAX_RESIDENTS, "large cities cap decorative residents at twelve")
	var all_routes_connected: bool = true
	for walker: Dictionary in life.walkers:
		var route: PackedVector3Array = walker.route
		for i: int in range(route.size()):
			var cell := Vector2i(roundi(route[i].x - 0.20), roundi(route[i].z - 0.20))
			if not economy.connected_roads.has(cell):
				all_routes_connected = false
			if i > 0 and not is_equal_approx(route[i].distance_to(route[i - 1]), 1.0):
				all_routes_connected = false
	check(all_routes_connected, "residents follow only connected road edges without diagonal shortcuts")
	var actor: Node3D = life.walkers[0].node
	var original: Vector3 = actor.position
	life.active = true
	life._process(0.2)
	check(not actor.position.is_equal_approx(original), "active residents visibly walk")
	var moved: Vector3 = actor.position
	life.active = false
	life._process(1.0)
	check(actor.position == moved, "paused city freezes resident movement")
	life.active = true
	life.reduced_motion = true
	life._process(1.0)
	check(actor.position == moved, "reduced motion keeps the city populated without walking animation")
	life.update_population(150)
	check(state.population == 200 and state.cash == 10000, "decorative population updates never mutate simulation data")
	var utility: DataStructure
	for cell: DataStructure in state.structures:
		if cell.structure == 16:
			utility = cell
	state.structures.erase(utility)
	economy.rebuild(state, builder.structures)
	life.rebuild(state, economy)
	check(life.walkers.is_empty() and life.warning_cells.has(Vector2i(0, -1)), "water loss updates warning markers and decorative activity")
	check(str(life.warning_cells.get(Vector2i(0, -1), "")) == "Nước", "housing marker explains the actual missing service")
	_add_cell(state, Vector2i(10, 10), 7)
	economy.rebuild(state, builder.structures)
	life.rebuild(state, economy)
	check(str(life.warning_cells.get(Vector2i(10, 10), "")) == "Đường", "isolated houses show a road warning on the map")
	check(life._markers.get_child_count() <= CityLife.MAX_MARKERS, "service labels stay bounded for mobile rendering")
	life.queue_free()
	await get_tree().process_frame


func check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + description)


func _recovery_budget(catalog: Array[Structure]) -> void:
	var state := DataMap.new()
	var economy := CityEconomy.new()
	economy.rebuild(state, catalog)
	economy.upkeep = 40
	state.peak_population = 199
	check(economy.recovery_reserve(state) == 0, "small towns retain normal operating charges")
	state.peak_population = 200
	state.cash = 1410
	check(economy.recovery_reserve(state) == 1400 and economy.operating_cost(state) == 10, "both missing utilities protect both station prices")
	state.cycle_seconds = 9
	economy.step(state)
	check(state.cash == 1400, "settlement debits only the available surplus")
	state.cash = 100
	state.cycle_seconds = 9
	economy.step(state)
	check(state.cash == 100 and economy.recovery_reserve(state) == 100, "a depleted reserve grants no money")
	state.cash = 2000
	economy.water = 200
	check(economy.recovery_reserve(state) == 800, "water alone leaves only the electricity reserve")
	state.population = 1
	check(economy.recovery_reserve(state) == 0, "operating charges resume with residents")
	state.population = 0
	state.play_mode = "sandbox"
	check(economy.recovery_reserve(state) == 0, "creative cities never participate in relief")
	economy.happiness = 100
	check(economy.revenue(100) == 50 and economy.revenue(200) == 75, "only housing income above 100 residents is discounted")


func _medals(catalog: Array[Structure]) -> void:
	var map := DataMap.new()
	var economy := CityEconomy.new()
	var fake := SaveStore.encode(map, catalog)
	fake.city_medals = 1
	check(SaveStore.decode(fake, catalog) == null, "early campaign cannot import unearned medal progress")
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		map.completed_objectives.append(str(objective.id))
	var old := SaveStore.encode(map, catalog)
	old.erase("city_medals")
	check(SaveStore.decode(old, catalog).city_medals == 0, "old completed save starts with zero medals")
	map.population = 800
	map.peak_population = 800
	economy.target_population = 200
	check(CityScenario.advance(map, economy, true) == 0, "service shortage cannot unlock population medal")
	economy.target_population = 800
	check(CityScenario.advance(map, economy, true) == 500 and map.city_medals == 1, "first medal unlocks green city challenge")
	check(CityScenario.advance(map, economy, true) == 0, "green city requires actual park access")
	economy.homes_with_park = 20
	check(CityScenario.advance(map, economy, true) == 500 and map.city_medals == 2, "green city rewards twenty served homes")
	economy.happiness = 89
	check(CityScenario.advance(map, economy, true) == 0, "prosperity requires happiness")
	economy.happiness = 90
	economy.upkeep = 1000
	check(CityScenario.advance(map, economy, true) == 0, "prosperity requires solvency")
	economy.upkeep = 100
	check(CityScenario.advance(map, economy, true) == 500, "prosperity rewards a healthy city")
	var restored := SaveStore.decode(SaveStore.encode(map, catalog), catalog)
	check(restored.city_medals == 3 and CityScenario.advance(restored, economy, true) == 0 and restored.cash == 11500, "reloading medals cannot duplicate rewards")
