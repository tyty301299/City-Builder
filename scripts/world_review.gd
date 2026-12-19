extends Node
## Explicit visual review of the world around the city: sky, light, countryside and
## the fresh-campaign start. Uses a separate save directory; never the player's saves.

var _directory: String


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("world-evidence")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	game.get_node("Builder").save_path = _directory.path_join("review-city.json")
	add_child(game)
	game.hud.select_play_mode("campaign")
	await _capture("start-menu")
	var builder: Node3D = game.get_node("Builder")
	builder.load_sample()
	builder.economy.step(builder.map)
	game._start()
	builder.simulation_enabled = false
	game.hud._toast.hide()
	game.view.frame_cells(builder.gridmap.get_used_cells(), true)
	await _capture("overview")
	game.view.set_zoom(game.view.MAX_ZOOM)
	game.view.camera.position.z = game.view.zoom
	await _capture("overview-max-zoom")
	game.view.camera_position = Vector3(18, 0, -18)
	game.view.position = game.view.camera_position
	game.view.camera_rotation.y += 90.0
	game.view.rotation_degrees = game.view.camera_rotation
	await _capture("max-zoom-pan-rotated")
	game.view.camera_rotation.y -= 90.0
	game.view.rotation_degrees = game.view.camera_rotation
	game.view.camera_position = Vector3(-18, 0, 4)
	game.view.position = game.view.camera_position
	game.view.set_zoom(40.0)
	game.view.camera.position.z = game.view.zoom
	await _capture("village-pan")
	game.view.camera_position = Vector3(18, 0, 0)
	game.view.position = game.view.camera_position
	await _capture("river-pan")
	game._open_menu()
	game._action("create_campaign")
	await _capture("campaign-welcome")
	game._action("story_continue")
	builder.simulation_enabled = false
	game.hud._toast.hide()
	await _capture("campaign-start")
	game.view.set_zoom(70.0)
	game.view.camera.position.z = game.view.zoom
	await _capture("campaign-zoom-70")
	game.view.set_zoom(game.view.MAX_ZOOM)
	game.view.camera.position.z = game.view.zoom
	await _capture("campaign-max-zoom")
	game.view.set_zoom(30.0)
	game.view.camera.position.z = game.view.zoom
	builder.select_structure(7)
	builder.selected_cell = Vector3i(-3, 0, -1)
	builder.has_selection = true
	builder._update_selector()
	builder.selection_changed.emit()
	await _capture("campaign-build-mode")
	builder.cancel_selection()
	builder.map.cash = 100000
	builder.map.population = 400
	builder.map.peak_population = 400
	game._action("land")
	await _capture("campaign-expand-preview")
	builder.cancel_selection()
	builder._dirty = false
	builder._save_debounce.stop()
	get_tree().root.size = Vector2i(1280, 720)
	await _capture("campaign-1280")
	get_tree().quit()


func _capture(label: String) -> void:
	for i: int in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
