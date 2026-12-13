class_name DevelopmentChecks
extends RefCounted

var _check: Callable
var _runner: Node


func run(runner: Node) -> void:
	_runner = runner
	_check = runner.check
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/development-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await runner.get_tree().process_frame
	_migration(b.structures)
	var fresh: DataMap = b._fresh_city("campaign")
	_check.call(fresh.plot_tier == 0 and CityDevelopment.plot_size(fresh.plot_tier) == 16, "new campaign begins with a sixteen-cell-wide plot")
	_check.call(b._fresh_city("sandbox").plot_tier == 2 and b._fresh_city("showcase").plot_tier == 2, "both creative modes start with the entire plot open")
	fresh.cash = 10000
	fresh.peak_population = 150
	fresh.population = 16
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		fresh.completed_objectives.append(str(objective.id))
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		fresh.seen_stories.append(str(story.id))
	var orientation: int = b.gridmap.get_orthogonal_index_from_basis(Basis(Vector3.UP, PI / 2.0))
	_add(fresh, Vector2i(0, -1), 7, orientation)
	_add(fresh, Vector2i(-1, 1), 15)
	_add(fresh, Vector2i(1, 1), 16)
	_add(fresh, Vector2i(0, -2), 13)
	b._apply_map(fresh)
	game._start()
	b.simulation_enabled = false
	await _upgrades(game, orientation)
	await _land(game)
	await _creative(game)
	b._dirty = false
	game.queue_free()
	await runner.get_tree().process_frame


func _upgrades(game: Node3D, orientation: int) -> void:
	var b: Node3D = game.builder
	var hud: CanvasLayer = game.hud
	var cell := Vector3i(0, 0, -1)
	_inspect(b, cell)
	var plan: Dictionary = b.upgrade_plan()
	_check.call(plan.source == 7 and plan.target == 8 and plan.cost == 170 and plan.old_capacity == 16 and plan.new_capacity == 32, "house A proposes B with real capacity and incremental price")
	_check.call(plan.old_upkeep == 1 and plan.new_upkeep == 2 and plan.served_capacity == 32 and plan.connected, "upgrade projection includes operating cost and connected service capacity")
	var before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	var visibility: Array[int] = [0]
	var changed: Callable = func() -> void: visibility[0] += 1
	hud._upgrade.visibility_changed.connect(changed)
	hud._context.visibility_changed.connect(changed)
	game._refresh()
	game._refresh()
	_check.call(visibility[0] == 0 and hud._upgrade.visible and not hud._upgrade.disabled, "upgrade action remains visible across economy refreshes without canceling presses")
	hud._upgrade.visibility_changed.disconnect(changed)
	hud._context.visibility_changed.disconnect(changed)
	hud._upgrade.pressed.emit()
	_check.call(b.mode == b.Mode.UPGRADE and b.gridmap.get_cell_item(cell) == 7 and b.map.cash == 10000 and not b._dirty, "upgrade preview keeps source house, cash and save state untouched")
	_check.call(hud._confirm.text == "Nâng · $170" and hud._hint.text.contains("16 → 32") and b._move_material.albedo_color.r > 0.9, "upgrade UI and gold ghost show the proposed result before payment")
	b.preview_at_screen(Vector2(100, 100))
	b.rotate_selection()
	_check.call(b.selected_cell == cell and b.gridmap.get_cell_item_orientation(cell) == orientation, "world taps and rotate cannot retarget an in-place upgrade")
	_check.call(b.save_city(true) == OK and SaveStore.encode(SaveStore.read_file(b.save_path, b.structures), b.structures) == before, "saving a pending upgrade persists the original house rather than the ghost")
	await _layout(game, "upgrade")
	game._action("cancel")
	_check.call(SaveStore.encode(b.snapshot(), b.structures) == before and not b.selector.visible, "cancel removes upgrade preview without changing money, orientation or map")
	b.map.peak_population = 0
	_inspect(b, cell)
	b.begin_upgrade()
	b.confirm_selection()
	_check.call(b.mode == b.Mode.UPGRADE and hud._confirm.disabled and b.gridmap.get_cell_item(cell) == 7 and b.map.cash == 10000, "campaign upgrade obeys the next model's population unlock")
	b.cancel_selection()
	b.map.peak_population = 150
	_inspect(b, cell)
	b.begin_upgrade()
	b.map.cash = 169
	b.changed.emit()
	b.confirm_selection()
	_check.call(hud._confirm.disabled and b.gridmap.get_cell_item(cell) == 7 and b.map.cash == 169, "funds are rechecked at confirmation rather than reserved by preview")
	b.map.cash = 10000
	b.changed.emit()
	b.confirm_selection()
	_check.call(b.mode == b.Mode.VIEW and b.gridmap.get_cell_item(cell) == 8 and b.map.cash == 9830 and b.gridmap.get_used_cells().size() == 7, "confirmation replaces one house and charges the difference exactly once")
	_check.call(b.gridmap.get_cell_item_orientation(cell) == orientation and b.economy.housing_capacity == 32, "upgrade preserves orientation and rebuilds real housing capacity")
	b.confirm_selection()
	_check.call(b.map.cash == 9830 and b.gridmap.get_used_cells().size() == 7, "double confirm cannot duplicate or double-charge an upgrade")
	b.begin_upgrade()
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(cell) == 9 and b.map.cash == 9580 and b.economy.housing_capacity == 50, "B upgrades to C with its own incremental cost")
	b.begin_upgrade()
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(cell) == 10 and b.map.cash == 9180 and b.economy.housing_capacity == 80, "C upgrades to D without changing its footprint")
	_check.call(hud._upgrade.disabled and hud._upgrade.text == "Đã tối đa" and (10000 - b.map.cash) + b.structures[7].price == b.structures[10].price, "highest house is terminal and cumulative investment equals its construction price")
	b.begin_upgrade()
	_check.call(b.mode == b.Mode.VIEW and b.map.cash == 9180, "highest-level action cannot open or charge another upgrade")
	_check.call(b.save_city(true) == OK, "upgraded city saves successfully")
	b.gridmap.set_cell_item(cell, GridMap.INVALID_CELL_ITEM)
	_check.call(b.load_city() and b.gridmap.get_cell_item(cell) == 10 and b.gridmap.get_cell_item_orientation(cell) == orientation and b.map.plot_tier == 0, "upgraded model, orientation and plot survive reload")
	# Reject edits to the captured source, including a different equal house.
	b.gridmap.set_cell_item(cell, 7, orientation)
	b._rebuild_economy()
	_inspect(b, cell)
	b.begin_upgrade()
	var cash: int = b.map.cash
	b.gridmap.set_cell_item(cell, 9, orientation)
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(cell) == 9 and b.map.cash == cash, "source replacement during preview is not overwritten by stale upgrade")
	b.cancel_selection()
	b.gridmap.set_cell_item(cell, 7, orientation)
	_inspect(b, cell)
	b.begin_upgrade()
	b.gridmap.set_cell_item(cell, 7, 0)
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item_orientation(cell) == 0 and b.map.cash == cash, "source orientation changes invalidate an upgrade proposal")
	b.cancel_selection()
	b.gridmap.set_cell_item(cell, 7, orientation)
	b.gridmap.set_cell_item(Vector3i(1, 0, -1), 7, orientation)
	_inspect(b, cell)
	b.begin_upgrade()
	b.selected_cell = Vector3i(1, 0, -1)
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(cell) == 7 and b.gridmap.get_cell_item(b.selected_cell) == 7 and b.map.cash == cash, "stale upgrade cannot retarget another matching house")
	b.cancel_selection()
	b.gridmap.set_cell_item(Vector3i(1, 0, -1), GridMap.INVALID_CELL_ITEM)
	b._rebuild_economy()
	b._mark_dirty()
	_inspect(b, cell)
	b.begin_upgrade()
	game._open_menu()
	_check.call(b.mode == b.Mode.VIEW and b.gridmap.get_cell_item(cell) == 7 and b.map.cash == cash, "menu cancels unconfirmed upgrade without buying it")
	game._start()
	b.simulation_enabled = false
	_inspect(b, cell)
	b.begin_upgrade()
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	b._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check.call(b.mode == b.Mode.VIEW and b.gridmap.get_cell_item(cell) == 7 and SaveStore.read_file(b.save_path, b.structures).structures.any(func(entry: DataStructure) -> bool: return entry.position == Vector2i(0, -1) and entry.structure == 7), "background save cannot commit the upgrade ghost")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	b.simulation_enabled = false
	var ordered: Array[Structure] = b.structures.duplicate()
	ordered.reverse()
	var reordered: DataMap = SaveStore.decode(SaveStore.encode(b.snapshot(), b.structures), ordered)
	var reordered_plan: Dictionary = CityDevelopment.upgrade_plan(reordered, ordered, Vector2i(0, -1))
	_check.call(ordered[int(reordered_plan.target)].resource_path.ends_with("building-small-b.tres") and reordered_plan.cost == 170, "upgrade links use stable IDs rather than catalog array positions")


func _land(game: Node3D) -> void:
	var b: Node3D = game.builder
	var hud: CanvasLayer = game.hud
	b.map.cash = 10000
	b.map.peak_population = 49
	var cell := Vector3i(0, 0, -1)
	_check.call(CityDevelopment.owns(b.map, Vector2i(-8, -8)) and CityDevelopment.owns(b.map, Vector2i(7, 7)) and not CityDevelopment.owns(b.map, Vector2i(8, 0)), "plot ownership includes exact cell bounds without an off-by-one edge")
	b.select_structure(7)
	b.selected_cell = Vector3i(8, 0, 0)
	b.has_selection = true
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(Vector3i(8, 0, 0)) == -1 and b.map.cash == 10000, "single-cell construction is blocked on unopened land")
	b.cancel_selection()
	_inspect(b, cell)
	b.begin_move()
	b.selected_cell = Vector3i(8, 0, 0)
	b.has_selection = true
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(cell) == 7 and b.gridmap.get_cell_item(Vector3i(8, 0, 0)) == -1, "move cannot bypass land ownership")
	b.cancel_selection()
	b.begin_road()
	b.preview_road(Vector2i(7, 0), Vector2i(9, 0))
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(Vector3i(7, 0, 0)) == -1 and b.map.cash == 10000 and not b.selection_error().is_empty(), "road crossing unopened land rejects the entire route, including the owned prefix")
	b.cancel_selection()
	var frontier: Array[Vector2i] = CityGuide._frontier({Vector2i(7, 0): true}, {Vector2i(7, 0): true}, b.map)
	_check.call(not frontier.has(Vector2i(8, 0)) and frontier.all(func(point: Vector2i) -> bool: return CityDevelopment.owns(b.map, point)), "automatic guidance never suggests locked neighboring cells")
	var before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	var previous_camera: Vector3 = game.view.camera_position
	var previous_zoom: float = game.view.zoom
	game._action("land")
	var plan: Dictionary = CityDevelopment.expansion_plan(b.map)
	_check.call(b.mode == b.Mode.EXPAND and plan.cost == 1200 and plan.required_population == 50 and plan.added_cells == 320, "expansion proposal exposes its price, population gate and actual added area")
	_check.call(game._plot_material.get_shader_parameter("owned_half") == 8.0 and game._plot_material.get_shader_parameter("preview_half") == 12.0 and game.get_node("Ground").visible, "land preview draws owned area and proposed ring separately")
	b.confirm_selection()
	_check.call(hud._confirm.disabled and SaveStore.encode(b.snapshot(), b.structures) == before, "locked expansion preview cannot charge or change the plot")
	await _layout(game, "land")
	b.map.peak_population = 50
	b.map.cash = 1199
	b.changed.emit()
	b.confirm_selection()
	_check.call(b.map.plot_tier == 0 and b.map.cash == 1199, "expansion rechecks the complete price at confirmation")
	b.map.cash = 10000
	b.changed.emit()
	game._action("cancel")
	_check.call(b.map.plot_tier == 0 and b.map.cash == 10000 and game.view.camera_position == previous_camera and is_equal_approx(game.view.zoom, previous_zoom), "canceling land preview preserves money and restores the original camera")
	var cells_before: Array = SaveStore.encode(b.snapshot(), b.structures).cells
	game._action("land")
	hud._confirm.pressed.emit()
	_check.call(b.mode == b.Mode.VIEW and b.map.plot_tier == 1 and b.map.cash == 8800, "land confirmation opens the next plot and pays exactly once")
	_check.call(SaveStore.encode(b.snapshot(), b.structures).cells == cells_before and hud._land.text.contains("24×24"), "opening land never moves existing cells and updates the visible plot size")
	b.confirm_selection()
	_check.call(b.map.plot_tier == 1 and b.map.cash == 8800, "double confirmation cannot buy a second land tier")
	_check.call(b.save_city(true) == OK and b.load_city() and b.map.plot_tier == 1 and b.map.cash == 8800, "owned area persists through save and reload")
	_check.call(CityDevelopment.owns(b.map, Vector2i(8, 0)) and CityDevelopment.owns(b.map, Vector2i(11, 11)) and not CityDevelopment.owns(b.map, Vector2i(12, 0)), "only the purchased ring becomes buildable")
	b.select_structure(7)
	b.selected_cell = Vector3i(8, 0, 0)
	b.has_selection = true
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(Vector3i(8, 0, 0)) == 7 and b.map.cash == 8620, "newly opened land accepts normal construction and pricing")
	b.cancel_selection()
	b.map.peak_population = 99
	b.map.cash = 5000
	game._action("land")
	b.confirm_selection()
	_check.call(b.map.plot_tier == 1 and hud._confirm.disabled, "second land tier has its own population gate")
	b.map.peak_population = 100
	b.map.cash = 2399
	b.confirm_selection()
	_check.call(b.map.plot_tier == 1 and b.map.cash == 2399, "second land tier cannot be bought with partial funds")
	b.map.cash = 5000
	b.confirm_selection()
	_check.call(b.map.plot_tier == 2 and b.map.cash == 2600 and CityDevelopment.owns(b.map, Vector2i(15, 15)), "second purchase opens all thirty-two cells at its own price")
	game._action("land")
	b.confirm_selection()
	_check.call(b.map.plot_tier == 2 and b.map.cash == 2600 and hud._confirm.disabled and hud._confirm.text == "Đã mở hết", "maximum plot cannot be purchased again")
	game._action("cancel")
	b.feedback.reduced_motion = true
	game._action("land")
	game._action("cancel")
	_check.call(game.view.position == game.view.camera_position and is_equal_approx(game.view.camera.position.z, game.view.zoom), "reduced motion restores the land camera immediately")
	b.feedback.reduced_motion = false
	game._action("land")
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check.call(b.mode == b.Mode.VIEW and game._land_camera.is_empty() and b.map.cash == 2600, "background cancels land preview and restores camera state")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	b.simulation_enabled = false
	var second := preload("res://scenes/main.tscn").instantiate()
	second.get_node("Builder").save_path = b.save_path.get_base_dir().path_join("separate/city.json")
	_runner.add_child(second)
	await _runner.get_tree().process_frame
	b.map.plot_tier = 0
	game._refresh()
	_check.call(game._plot_material != second._plot_material and game._plot_material.get_shader_parameter("owned_half") == 8.0 and second._plot_material.get_shader_parameter("owned_half") == 16.0, "plot materials are per scene rather than mutating shared ground resources")
	b.map.plot_tier = 2
	game._refresh()
	second.queue_free()
	await _runner.get_tree().process_frame


func _creative(game: Node3D) -> void:
	game._open_menu()
	game._action("create_sandbox")
	var b: Node3D = game.builder
	b.simulation_enabled = false
	b.select_structure(7)
	b.selected_cell = Vector3i(0, 0, -1)
	b.has_selection = true
	b.confirm_selection()
	_inspect(b, Vector3i(0, 0, -1))
	for target: int in [8, 9, 10]:
		b.begin_upgrade()
		_check.call(b.upgrade_plan().cost == 0 and b.map.peak_population == 0 and not game.hud._confirm.disabled, "Sandbox bypasses money and population requirements for upgrade %d" % target)
		b.confirm_selection()
		_check.call(b.gridmap.get_cell_item(Vector3i(0, 0, -1)) == target and b.map.cash == 0, "Sandbox upgrade %d preserves free-economy rule" % target)
	_check.call(b.map.plot_tier == 2 and b.map.completed_objectives.is_empty() and b.map.seen_stories.is_empty(), "creative upgrades never fabricate campaign rewards or reduce open land")
	game._action("land")
	_check.call(game.hud._confirm.disabled and game.hud._confirm.text == "Đã mở hết", "Sandbox clearly reports its already-open full plot")
	game._action("cancel")
	_check.call(b.save_city(true) == OK and b.load_city() and b.gridmap.get_cell_item(Vector3i(0, 0, -1)) == 10 and b.map.plot_tier == 2, "creative upgraded house and full plot survive reload")


func _migration(catalog: Array[Structure]) -> void:
	var legacy := DataMap.new()
	legacy.cash = 4321
	_add(legacy, Vector2i(15, 15), 9, 22)
	for version: int in [1, 2, 3]:
		var document: Dictionary = SaveStore.encode(legacy, catalog)
		document.schema_version = version
		document.erase("plot_tier")
		if version < 3:
			document.erase("play_mode")
		if version == 1:
			document.quest_step = 0
		var restored: DataMap = SaveStore.decode(document, catalog)
		_check.call(restored != null and restored.plot_tier == 2 and restored.cash == 4321 and restored.structures[0].position == Vector2i(15, 15) and restored.structures[0].orientation == 22, "schema %d keeps all legacy land, money, coordinates and rotation" % version)
		_check.call(SaveStore.decode(SaveStore.encode(restored, catalog), catalog).plot_tier == 2, "legacy schema %d round-trips in schema four without relocking land" % version)
	for tier: Variant in [-1, 3, 1.5, "1", null]:
		var invalid: Dictionary = SaveStore.encode(legacy, catalog)
		invalid.plot_tier = tier
		_check.call(SaveStore.decode(invalid, catalog) == null, "invalid land tier rejected: %s" % str(tier))
	var locked: Dictionary = SaveStore.encode(legacy, catalog)
	locked.plot_tier = 0
	_check.call(SaveStore.decode(locked, catalog) == null, "new schema rejects cells outside its claimed owned region")
	var missing: Dictionary = SaveStore.encode(DataMap.new(), catalog)
	missing.erase("plot_tier")
	_check.call(SaveStore.decode(missing, catalog) == null, "schema four requires explicit land ownership metadata")
	for mode: String in ["sandbox", "showcase"]:
		var creative := DataMap.new()
		creative.play_mode = mode
		var document: Dictionary = SaveStore.encode(creative, catalog)
		document.plot_tier = 0
		_check.call(SaveStore.decode(document, catalog) == null, "creative %s cannot claim a locked plot in schema four" % mode)
		document.schema_version = 3
		document.erase("plot_tier")
		_check.call(SaveStore.decode(document, catalog).plot_tier == 2, "legacy creative %s migrates to the full open plot" % mode)


func _layout(game: Node3D, action: String) -> void:
	var tree: SceneTree = _runner.get_tree()
	var previous_size: Vector2i = tree.root.size
	for size: Vector2i in [Vector2i(667, 375), Vector2i(844, 390), Vector2i(1280, 720)]:
		tree.root.size = size
		await tree.process_frame
		await tree.process_frame
		var viewport: Rect2 = game.hud.get_viewport().get_visible_rect()
		_check.call(viewport.encloses(game.hud._context.get_global_rect()) and game.hud._context.get_global_rect().encloses(game.hud._confirm.get_global_rect()) and viewport.encloses(game.hud._land.get_global_rect()), "%s confirmation and land controls fit %s" % [action, size])
	tree.root.size = previous_size
	await tree.process_frame


func _inspect(builder: Node3D, cell: Vector3i) -> void:
	builder.set_mode(builder.Mode.VIEW)
	builder.selected_cell = cell
	builder.has_selection = true
	builder.selection_changed.emit()


func _add(map: DataMap, cell: Vector2i, item: int, orientation: int = 0) -> void:
	var entry := DataStructure.new()
	entry.position = cell
	entry.structure = item
	entry.orientation = orientation
	map.structures.append(entry)
