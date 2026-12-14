class_name ServiceViewChecks
extends RefCounted

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/services-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await runner.get_tree().process_frame
	var map: DataMap = b._fresh_city("sandbox")
	b.active_slot = "sandbox"
	_add(map, Vector2i(0, -1), 7)
	_add(map, Vector2i(1, -1), 10)
	_add(map, Vector2i(7, 7), 7)
	_add(map, Vector2i(7, 6), 0)
	_add(map, Vector2i(-1, 1), 15)
	_add(map, Vector2i(1, 1), 16)
	_add(map, Vector2i(0, -4), 13)
	map.population = 10
	map.peak_population = 10
	b._apply_map(map)
	game._start()
	b.simulation_enabled = false
	var before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	var economy: CityEconomy = b.economy
	var catalog: Array[Structure] = b.structures
	_check.call(_status("roads", map, Vector2i.ZERO, economy, catalog).status == CityServiceView.GOOD, "entry road is connected in the road layer")
	_check.call(_status("roads", map, Vector2i(7, 6), economy, catalog).status == CityServiceView.BLOCKED, "isolated road never appears connected")
	_check.call(_status("roads", map, Vector2i(7, 7), economy, catalog).status == CityServiceView.BLOCKED, "adjacency to an isolated road does not activate a home")
	_check.call(_status("power", map, Vector2i(-1, 1), economy, catalog).status == CityServiceView.SOURCE, "connected power source shows its real capacity")
	_check.call(_status("water", map, Vector2i(0, -1), economy, catalog).status == CityServiceView.GOOD, "sufficient aggregate water serves connected homes")
	_check.call(_status("power", map, Vector2i(7, 7), economy, catalog).message.contains("đường"), "disconnected housing explains roads before utility capacity")
	_check.call(_status("parks", map, Vector2i(0, -1), economy, catalog).status == CityServiceView.GOOD, "park layer includes homes exactly three Manhattan cells away")
	_check.call(_status("parks", map, Vector2i(1, -1), economy, catalog).status == CityServiceView.WARNING, "diagonal distance does not incorrectly extend park coverage")
	var coverage: Array[Vector2i] = CityServiceView.park_coverage(map, catalog)
	_check.call(coverage.size() == 25 and coverage.has(Vector2i(0, -1)) and not coverage.has(Vector2i(1, -1)), "park coverage uses the same diamond as the economic rule")
	_add(map, Vector2i(1, -4), 13)
	var merged: Array[Vector2i] = CityServiceView.park_coverage(map, catalog)
	_check.call(merged.size() < 50 and merged.size() > 25, "overlapping park areas draw each cell only once")
	map.plot_tier = 0
	_add(map, Vector2i(7, 7), 13)
	_check.call(CityServiceView.park_coverage(map, catalog).all(func(point: Vector2i) -> bool: return CityDevelopment.owns(map, point)), "park overlays never shade unopened land")
	# Return to the original fixture before live UI and invalidation checks.
	b._apply_map(SaveStore.decode(before, catalog))
	map = b.map
	economy = b.economy
	game._action("services")
	_check.call(game.hud._service_layer == "roads" and game.service_overlay.visible and not game.hud._mission_button.visible, "service tool opens a road layer while preserving the map view")
	_check.call(not b.life._markers.visible and game.hud._service_panel.visible, "layer markers replace warning labels while the layer is open")
	var count: int = game.service_overlay.rebuild_count
	game._refresh()
	game._refresh()
	_check.call(game.service_overlay.rebuild_count == count, "unchanged economy refreshes do not rebuild overlay meshes")
	game._action("service_water")
	b.selected_cell = Vector3i(0, 0, -1)
	b.has_selection = true
	b.selection_changed.emit()
	_check.call(game.hud._hint.text.contains("Đủ nước") and game.hud._context.visible and game.hud._service_panel.visible, "tapping housing explains the selected service in the inspection panel")
	_check.call(game.hud._service_summary.text.contains("không có dây/ống"), "utility layer explains aggregate service rather than implying individual allocation")
	b.gridmap.set_cell_item(Vector3i(1, 0, 1), GridMap.INVALID_CELL_ITEM)
	b._rebuild_economy()
	b.changed.emit()
	_check.call(game.hud._hint.text.contains("Chưa có nguồn nước") and _entry(game.service_overlay.entries, Vector2i(0, -1)).status == CityServiceView.BLOCKED, "removing a utility updates both map symbols and selected-house explanation immediately")
	b.gridmap.set_cell_item(Vector3i(1, 0, 1), 16)
	# More housing than water capacity: all connected homes share the warning.
	for point: Vector3i in [Vector3i(-1, 0, -1), Vector3i(1, 0, -1), Vector3i(0, 0, 1)]:
		b.gridmap.set_cell_item(point, 10)
	b._rebuild_economy()
	b.changed.emit()
	var first: Dictionary = _entry(game.service_overlay.entries, Vector2i(0, -1))
	var second: Dictionary = _entry(game.service_overlay.entries, Vector2i(-1, -1))
	_check.call(first.status == CityServiceView.WARNING and second.status == CityServiceView.WARNING, "partial global supply warns all connected homes without inventing per-home allocation")
	game._action("service_parks")
	_check.call(not game.service_overlay.coverage.is_empty() and game.service_overlay._coverage_batch.multimesh.instance_count <= CityServiceOverlay.MAX_CELLS, "park coverage renders as a bounded batch")
	for size: Vector2i in [Vector2i(667, 375), Vector2i(844, 390), Vector2i(1280, 720)]:
		runner.get_tree().root.size = size
		await runner.get_tree().process_frame
		await runner.get_tree().process_frame
		var viewport: Rect2 = game.hud.get_viewport().get_visible_rect()
		_check.call(viewport.encloses(game.hud._service_panel.get_global_rect()) and not game.hud._service_panel.get_global_rect().intersects(game.hud._context.get_global_rect()), "service panel fits without overlapping inspection at %s" % size)
		for button: Button in game.hud._service_buttons.values():
			_check.call(game.hud._service_panel.get_global_rect().encloses(button.get_global_rect()), "service tab stays inside its panel at %s" % size)
	game.hud._toggle_details()
	_check.call(not game.service_overlay.visible and b.life._markers.visible and game.hud._service_layer.is_empty(), "opening city details immediately clears service overlays")
	game._action("services")
	game.hud.open_category(3)
	_check.call(not game.service_overlay.visible and game.hud._service_layer.is_empty(), "opening catalog clears service overlay immediately")
	game.hud.close_catalog()
	game._action("services")
	b.select_structure(7)
	_check.call(not game.service_overlay.visible and game.hud._service_layer.is_empty(), "entering a construction preview closes the service layer")
	game._action("services")
	_check.call(game.hud._service_layer.is_empty() and b.mode == b.Mode.BUILD, "service tool cannot interrupt an unconfirmed build")
	b.cancel_selection()
	game._action("services")
	game.hud.set_scenic(true)
	_check.call(not game.service_overlay.visible and not b.life._markers.visible, "scenic view hides service symbols and warnings")
	game.hud.set_scenic(false)
	game._action("services")
	game._open_menu()
	_check.call(not game.service_overlay.visible and game.hud._service_layer.is_empty(), "menu hides transient layer state")
	game._action("service_water")
	_check.call(game.hud._service_layer.is_empty(), "service actions cannot open behind the menu")
	game._start()
	b.simulation_enabled = false
	game._action("services")
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check.call(not game.service_overlay.visible and game.hud._service_layer.is_empty(), "background clears service layer and leaves city paused")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	b.simulation_enabled = false
	b._apply_map(SaveStore.decode(before, catalog))
	game._action("services")
	game._action("service_power")
	game._action("service_parks")
	game._action("service_close")
	_check.call(SaveStore.encode(b.snapshot(), catalog) == before and not b._dirty, "viewing and closing every layer never changes cash, progress, plot or structures")
	_check.call(b.save_city(true) == OK and not SaveStore.encode(SaveStore.read_file(b.save_path, catalog), catalog).has("service_layer"), "layer selection is transient and keeps schema four unchanged")
	_check.call(game.service_overlay.get_child_count() == 5 and game.service_overlay._batches.all(func(batch: MultiMeshInstance3D) -> bool: return batch.multimesh.instance_count <= CityServiceOverlay.MAX_CELLS), "service rendering uses five bounded batches and no per-cell scene nodes")
	b._dirty = false
	game.queue_free()
	await runner.get_tree().process_frame


func _status(layer: String, map: DataMap, point: Vector2i, economy: CityEconomy, catalog: Array[Structure]) -> Dictionary:
	for cell: DataStructure in map.structures:
		if cell.position == point:
			return CityServiceView.describe(layer, cell, economy, catalog)
	return {}


func _entry(entries: Array[Dictionary], point: Vector2i) -> Dictionary:
	for entry: Dictionary in entries:
		if entry.cell == point:
			return entry
	return {}


func _add(map: DataMap, point: Vector2i, item: int) -> void:
	var cell := DataStructure.new()
	cell.position = point
	cell.structure = item
	map.structures.append(cell)
