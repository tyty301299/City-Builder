extends Node
## Isolated native fixture. Embedded dialogs are included in viewport screenshots.

var _directory: String
var _failed: bool = false


func _ready() -> void:
	get_tree().root.gui_embed_subwindows = true
	_directory = ProjectSettings.globalize_path("res://build/evidence/interaction-qa")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = _directory.path_join("fixture/city-v1.json")
	add_child(game)
	game._action("create_showcase")
	game._action("create_sandbox")
	b.set_process(false)
	b.life.set_process(false)
	b.life.traffic.set_process(false)
	var sparse: DataMap = b._fresh_city("sandbox")
	for item: Array in [[7, -1, -1], [7, 0, -1], [7, 1, -1], [15, -1, 1], [16, 1, 1]]:
		var cell := DataStructure.new()
		cell.position = Vector2i(item[1], item[2])
		cell.structure = item[0]
		sparse.structures.append(cell)
	sparse.population = 40
	sparse.peak_population = 40
	b._apply_map(sparse)
	b.save_city(true)
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	game.view.frame_cells(b.gridmap.get_used_cells(), true)
	await _capture("neighborhood-overview")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	game._action("sample")
	assert(game.hud._dialog.visible and not b.simulation_enabled and not b.input_enabled)
	await _capture("confirmation-paused", func() -> bool: return game.hud._dialog.visible and not b.simulation_enabled, func() -> void:
		game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		if not game.hud._dialog.visible:
			game._action("sample")
	)
	game.hud._dialog.get_cancel_button().pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(not game.hud._dialog.visible and game.hud._pending_action.is_empty())
	await _capture("confirmation-cancelled")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	game._action("sample")
	game.hud._dialog.get_ok_button().pressed.emit()
	assert(b.active_slot == "showcase" and not game.hud._dialog.visible)
	await _capture("confirmation-committed")
	game._open_menu()
	game._action("open_sandbox")
	var map: DataMap = b._fresh_city("sandbox")
	map.structures.clear()
	map.population = 200
	map.peak_population = 200
	for x: int in range(-16, 16):
		for y: int in range(-16, 16):
			var cell := DataStructure.new()
			cell.position = Vector2i(x, y)
			cell.structure = 0 if y % 4 == 0 or x == 0 else (13 if x % 5 == 0 else 7)
			if cell.position == Vector2i(1, 1):
				cell.structure = 15
			elif cell.position == Vector2i(1, 2):
				cell.structure = 16
			elif cell.position == Vector2i(1, -1):
				cell.structure = 6
			map.structures.append(cell)
	b._apply_map(map)
	game.view.frame_cells(b.gridmap.get_used_cells(), true)
	game.hud._toast.hide()
	await _capture("full-plot-overview")
	for layer: String in ["roads", "power", "parks"]:
		game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		game._action("service_" + layer)
		await _capture("full-plot-" + layer, func() -> bool: return game.hud._service_layer == layer and game.service_overlay.visible, func() -> void:
			game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			game._action("service_" + layer)
		)
	b._dirty = false
	b._save_debounce.stop()
	if _failed:
		get_tree().quit(2)
		return
	print("INTERACTION NATIVE CHECKS: real cancel/OK buttons, paused modal, full plot rendered")
	if OS.get_cmdline_user_args().has("--capture-only"):
		get_tree().quit()


func _capture(label: String, guard: Callable = Callable(), prepare: Callable = Callable()) -> void:
	print("INTERACTION CAPTURE: " + label + " · waiting for render")
	for i: int in range(12):
		await get_tree().process_frame
	# Restore the requested synthetic state immediately before drawing. Real
	# background cancellation is tested with the production scene headlessly.
	if prepare.is_valid():
		prepare.call()
	# A covered macOS window may skip automatic draws. Finish this fixture frame
	# explicitly so the capture coroutine does not wait for window activation.
	RenderingServer.force_draw(false)
	if guard.is_valid():
		if not bool(guard.call()):
			_failed = true
			push_error("FAIL: fixture state interrupted before capture: " + label)
			return
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
	print("INTERACTION CAPTURE: " + label + " · saved")
