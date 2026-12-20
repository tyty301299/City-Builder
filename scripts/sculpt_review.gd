extends Node
## Visual review of the terrain tools (Địa hình): panel on hills, mid-stroke, water level
## and a fresh campaign's natural land. Uses its own save directory; never player saves.
## Add `--simulate-notch` after `--` for iPhone safe-area insets.

var _directory: String


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("sculpt-evidence")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var suffix: String = "-notch" if OS.get_cmdline_user_args().has("--simulate-notch") else ""
	var game := preload("res://scenes/main.tscn").instantiate()
	game.get_node("Builder").save_path = _directory.path_join("review-city.json")
	add_child(game)
	await get_tree().process_frame
	game._action("create_campaign")
	await get_tree().process_frame
	var builder: Node3D = game.get_node("Builder")
	if game._story_open:
		game._action("story_continue")
	builder.simulation_enabled = false
	game.hud._toast.hide()
	_frame(game, Vector3(0, 0, 0), 64.0, 45.0, -35.0)
	await _capture("campaign-start" + suffix)
	# Sandbox: the whole natural land is owned and sculptable.
	game._action("create_sandbox")
	await get_tree().process_frame
	if game._story_open:
		game._action("story_continue")
	builder.simulation_enabled = false
	game.hud._toast.hide()
	_frame(game, Vector3(-2, 0, -6), 46.0, 45.0, -38.0)
	await _capture("sandbox-hills" + suffix)
	game._action("terrain")
	game.hud.show_coach()
	await _capture("sculpt-panel" + suffix, 30)
	game.hud.hide_coach()
	game.hud._toast.hide()
	var sculpt: CitySculpt = game.sculpt
	game._action("sculpt_size_2")
	game._action("sculpt_strength_1")
	var point: Vector3 = builder.terrain.surface(-1.0, -6.0)
	sculpt.begin_stroke(point)
	for i: int in range(40):
		sculpt.move_stroke(builder.terrain.surface(-1.0 + i * 0.06, -6.0))
		await get_tree().process_frame
	await _capture("sculpt-mid-stroke" + suffix, 2)
	sculpt.end_stroke()
	game.hud._toast.hide()
	game._action("sculpt_tool_4")
	sculpt.begin_stroke(builder.terrain.surface(-5.0, 5.0))
	for i: int in range(50):
		sculpt.move_stroke(builder.terrain.surface(-5.0 + i * 0.12, 5.0 + sin(i * 0.2)))
		await get_tree().process_frame
	sculpt.end_stroke()
	_frame(game, Vector3(-2, 0, 4), 40.0, 20.0, -52.0)
	await _capture("sculpt-dig-tilted" + suffix)
	game._action("sculpt_tool_5")
	game._action("sculpt_water_up")
	game._action("sculpt_water_up")
	game.hud._toast.hide()
	await _capture("sculpt-water-level" + suffix)
	game._action("sculpt_done")
	await _capture("sculpt-closed" + suffix, 30)
	get_tree().quit()


func _frame(game: Node3D, center: Vector3, zoom: float, yaw: float, pitch: float) -> void:
	var view: Node3D = game.view
	view.camera_position = center
	view.camera_rotation = Vector3(pitch, yaw, 0.0)
	view.set_zoom(zoom)
	view.position = center
	view.rotation_degrees = view.camera_rotation
	view.camera.position = Vector3(0, 0, zoom)


func _capture(label: String, frames: int = 12) -> void:
	for i: int in range(frames):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
