extends Node
## Native-rendered evidence; all writes stay inside its supplied fixture folder.

var _directory: String


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("development-evidence")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = _directory.path_join("review-city.json")
	add_child(game)
	var state: DataMap = b._fresh_city("campaign")
	state.cash = 5000
	state.peak_population = 150
	state.population = 16
	for i: int in range(5):
		state.completed_objectives.append(str(CityScenario.CAMPAIGN.objectives[i].id))
	state.seen_stories.assign(["welcome", "first_neighbors"])
	for item: Array in [[7, 0, -1], [15, -1, 1], [16, 1, 1], [13, 0, -2]]:
		var cell := DataStructure.new()
		cell.position = Vector2i(item[1], item[2])
		cell.structure = int(item[0])
		state.structures.append(cell)
	b._apply_map(state)
	game._start()
	b.simulation_enabled = false
	game.view.frame_cells(b.gridmap.get_used_cells(), true)
	game.hud._toast.hide()
	await _capture("development-overview")
	_inspect(b, Vector3i(0, 0, -1))
	await _capture("house-inspection")
	b.begin_upgrade()
	await _capture("upgrade-ready")
	b.map.cash = 169
	b.changed.emit()
	await _capture("upgrade-unaffordable")
	b.map.cash = 5000
	b.map.peak_population = 0
	b.changed.emit()
	await _capture("upgrade-locked")
	b.map.peak_population = 150
	b.cancel_selection()
	await _capture("upgrade-cancelled")
	_inspect(b, Vector3i(0, 0, -1))
	b.begin_upgrade()
	b.confirm_selection()
	b.feedback.clear_effects()
	game.hud._toast.hide()
	await _capture("upgrade-committed")
	for i: int in range(2):
		b.begin_upgrade()
		b.confirm_selection()
	b.feedback.clear_effects()
	game.hud._toast.hide()
	await _capture("house-max")
	var saved_cash: int = b.map.cash
	game._action("land")
	await _capture("land-preview")
	b.map.peak_population = 49
	b.changed.emit()
	await _capture("land-locked")
	b.map.peak_population = 150
	b.map.cash = 1199
	b.changed.emit()
	await _capture("land-unaffordable")
	b.map.cash = saved_cash
	b.changed.emit()
	game._action("cancel")
	await _capture("land-cancelled")
	game._action("land")
	b.confirm_selection()
	game.hud._toast.hide()
	await _capture("land-opened")
	b.select_structure(7)
	b.selected_cell = Vector3i(8, 0, 0)
	b.has_selection = true
	b.selector.position = Vector3(b.selected_cell)
	b._update_selector()
	b.selection_changed.emit()
	var frame: Array[Vector3i] = b.gridmap.get_used_cells()
	frame.append(b.selected_cell)
	game.view.frame_cells(frame, true)
	await _capture("new-land-build")
	b.cancel_selection()
	game._open_menu()
	game._action("create_sandbox")
	b.simulation_enabled = false
	b.select_structure(7)
	b.selected_cell = Vector3i(0, 0, -1)
	b.has_selection = true
	b.confirm_selection()
	b.feedback.clear_effects()
	_inspect(b, Vector3i(0, 0, -1))
	b.begin_upgrade()
	game.view.frame_cells(b.gridmap.get_used_cells(), true)
	game.hud._toast.hide()
	await _capture("sandbox-free-upgrade")
	b.confirm_selection()
	b.feedback.clear_effects()
	game.hud._toast.hide()
	await _capture("sandbox-upgraded")
	game._action("land")
	await _capture("sandbox-full-land")
	game._action("cancel")
	b._dirty = false
	b._save_debounce.stop()
	if OS.get_cmdline_user_args().has("--capture-only"):
		get_tree().quit()


func _inspect(builder: Node3D, cell: Vector3i) -> void:
	builder.cancel_selection()
	builder.selected_cell = cell
	builder.has_selection = true
	builder.selection_changed.emit()


func _capture(label: String) -> void:
	for i: int in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
