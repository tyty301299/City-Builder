extends Node
## Explicit visual-review export only. Uses a separate save store and demo map.

var _directory: String


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("layout-evidence")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	game.get_node("Builder").save_path = _directory.path_join("review-city.json")
	add_child(game)
	if OS.get_cmdline_user_args().has("--sandbox-review"):
		game.hud.select_play_mode("campaign")
	await _capture("start-menu")
	if OS.get_cmdline_user_args().has("--sandbox-review"):
		await _capture_sandbox(game)
		if OS.get_cmdline_user_args().has("--capture-only"):
			get_tree().quit()
		return
	var builder: Node3D = game.get_node("Builder")
	builder.load_sample()
	builder.economy.step(builder.map)
	builder._dirty = false
	builder._save_debounce.stop()
	game._start()
	builder.simulation_enabled = false
	game.get_node("CanvasLayer")._toast.hide()
	get_tree().root.size = Vector2i(1280, 720)
	game.view.frame_cells(builder.gridmap.get_used_cells(), true)
	await _capture("overview")
	game.get_node("CanvasLayer").set_scenic(true)
	await _capture("scenic")
	game.get_node("CanvasLayer").set_scenic(false)
	game.get_node("CanvasLayer").open_category(1)
	await _capture("catalog")
	game.get_node("CanvasLayer")._choose_structure(7)
	builder.preview_at_screen(Vector2(640, 340))
	await _capture("placement")
	game._action("cancel")
	game.get_node("CanvasLayer")._toggle_details()
	await _capture("details")
	game.get_node("CanvasLayer")._hide_details()
	game._open_menu()
	await _capture("menu")
	game.get_node("CanvasLayer").confirm_action("new", "Bắt đầu thành phố mới? Bản lưu hiện tại sẽ được thay thế khi lưu thành phố mới.")
	await _capture("confirmation")
	game.get_node("CanvasLayer")._dialog.hide()
	game._start()
	builder.simulation_enabled = false
	get_tree().root.size = Vector2i(1558, 720)
	game.view.frame_cells(builder.gridmap.get_used_cells(), true)
	await _capture("wide")
	if OS.get_cmdline_user_args().has("--tools-review"):
		await _capture_tools(game)
	if OS.get_cmdline_user_args().has("--capture-only"):
		get_tree().quit()
		return
	get_tree().root.size = Vector2i(1280, 720)
	builder.simulation_enabled = true
	# Stay open for a person to interact with the real game after capture.


func _capture_sandbox(game: Node3D) -> void:
	get_tree().root.size = Vector2i(1280, 720)
	game.hud.select_play_mode("sandbox")
	await _capture("sandbox-selection")
	game._action("create_sandbox")
	game.builder.simulation_enabled = false
	game.hud._toast.hide()
	await _capture("sandbox-start")
	game.hud.open_category(1)
	await _capture("sandbox-catalog")
	game.hud.close_catalog()
	for entry: Array in [[10, 0, -1], [15, -1, 1], [16, 1, 1], [13, 0, -2], [14, -2, -1], [6, 2, 0]]:
		game.builder.select_structure(int(entry[0]))
		game.builder.selected_cell = Vector3i(entry[1], 0, entry[2])
		game.builder.has_selection = true
		game.builder.confirm_selection()
	game.builder.cancel_selection()
	game.builder.simulation_enabled = true
	for i: int in range(20):
		game.builder._process(1.0)
	game.builder.simulation_enabled = false
	var frame: Array[Vector3i] = game.builder.gridmap.get_used_cells()
	frame.append(Vector3i(-4, 0, 3))
	game.view.frame_cells(frame, true)
	game.view.set_zoom(game.view.zoom * 1.15)
	game.view.camera.position.z = game.view.zoom
	game.hud._toast.hide()
	await _capture("sandbox-neighborhood")
	game.builder.begin_road()
	game.builder.preview_road(Vector2i(-1, 0), Vector2i(-4, 3))
	await _capture("sandbox-free-road")
	game.builder.cancel_selection()
	game.hud._toggle_details()
	await _capture("sandbox-services")
	game.hud._hide_details()
	game._open_menu()
	await _capture("sandbox-menu")
	game._action("create_campaign")
	await _capture("campaign-welcome")
	game._action("story_continue")
	game.builder.simulation_enabled = false
	game.builder.show_suggestion(7, Vector2i(0, -1))
	await _capture("campaign-paid-build")
	game._open_menu()
	game.hud.select_play_mode("sandbox")
	await _capture("separate-slots")
	game._action("open_sandbox")
	game.builder.simulation_enabled = false
	game.hud._toast.hide()
	await _capture("sandbox-restored")
	game._open_menu()
	game._action("create_showcase")
	game.builder.simulation_enabled = false
	game.hud._toast.hide()
	await _capture("showcase-free")
	game._open_menu()
	game.hud.select_play_mode("sandbox")
	game.hud._new.pressed.emit()
	await _capture("reset-slot-confirmation")
	game.hud._dialog.hide()
	game.builder._dirty = false
	game.builder._save_debounce.stop()


func _capture_tools(game: Node3D) -> void:
	get_tree().root.size = Vector2i(1280, 720)
	var state := DataMap.new()
	game.builder.active_slot = "campaign"
	game.builder.save_path = game._slots.path_for("campaign")
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		state.completed_objectives.append(str(objective.id))
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		state.seen_stories.append(str(story.id))
	for entry: Array in [[0, 0, 0], [1, 0, 0], [2, 0, 0], [3, 0, 0], [4, 0, 0], [0, -1, 7], [1, -1, 8], [2, -1, 9], [3, -1, 10], [1, 1, 15], [2, 1, 16], [3, 1, 13]]:
		var cell := DataStructure.new()
		cell.position = Vector2i(entry[0], entry[1])
		cell.structure = int(entry[2])
		if cell.structure == 0:
			cell.orientation = game.builder.gridmap.get_orthogonal_index_from_basis(Basis(Vector3.UP, PI / 2.0))
		state.structures.append(cell)
	game.builder._apply_map(state)
	game._start()
	game.builder.simulation_enabled = false
	var frame: Array[Vector3i] = game.builder.gridmap.get_used_cells()
	frame.append(Vector3i(7, 0, 3))
	game.view.frame_cells(frame, true)
	game.view.set_zoom(game.view.zoom * 1.2)
	game.view.camera.position.z = game.view.zoom
	game.hud._toast.hide()
	game.hud.open_category(0)
	await _capture("road-catalog")
	game.hud._draw_road.pressed.emit()
	game.builder.preview_road(Vector2i(4, 0), Vector2i(7, 3))
	await _capture("road-valid")
	game.builder.map.cash = 20
	game.builder.preview_road(Vector2i(4, 0), Vector2i(7, 3))
	await _capture("road-insufficient")
	game.builder.map.cash = 10000
	game.builder.preview_road(Vector2i(0, -2), Vector2i(0, 1))
	await _capture("road-blocked")
	game.builder.cancel_selection()
	game.builder.preview_at_screen(game.view.camera.unproject_position(Vector3(2, 0, -1)))
	await _capture("move-inspection")
	game.hud._move.pressed.emit()
	game.builder.preview_at_screen(game.view.camera.unproject_position(Vector3(5, 0, -1)))
	await _capture("move-valid")
	game.builder.preview_at_screen(game.view.camera.unproject_position(Vector3(3, 0, -1)))
	await _capture("move-blocked")
	game.builder.preview_at_screen(game.view.camera.unproject_position(Vector3(5, 0, -1)))
	game.builder.confirm_selection()
	game.hud._toast.hide()
	await _capture("move-after")
	game.builder._dirty = false
	game.builder._save_debounce.stop()


func _capture(label: String) -> void:
	for i: int in range(10):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var result: Error = get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
	var file := FileAccess.open(_directory.path_join(label + ".txt"), FileAccess.WRITE)
	if file:
		file.store_string("Visual-review fixture; real rendered Godot UI. Capture status: %s" % result)
