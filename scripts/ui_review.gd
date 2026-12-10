extends Node
## Explicit visual-review export only. Uses a separate save store and demo map.

var _directory: String


func _ready() -> void:
	var executable_dir: String = OS.get_executable_path().get_base_dir()
	_directory = executable_dir.get_base_dir().get_base_dir().get_base_dir().path_join("layout-evidence")
	DirAccess.make_dir_recursive_absolute(_directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	game.get_node("Builder").save_path = _directory.path_join("review-city.json")
	add_child(game)
	var builder: Node3D = game.get_node("Builder")
	builder.load_sample()
	builder.economy.step(builder.map)
	builder._dirty = false
	builder._save_debounce.stop()
	game._start()
	builder.simulation_enabled = false
	get_tree().root.size = Vector2i(1280, 720)
	await _capture("overview")
	game.get_node("CanvasLayer").open_category(1)
	await _capture("catalog")
	game.get_node("CanvasLayer")._choose_structure(7)
	builder.preview_at_screen(Vector2(640, 340))
	await _capture("placement")
	game._action("cancel")
	game._open_menu()
	await _capture("menu")
	game._start()
	builder.simulation_enabled = false
	get_tree().root.size = Vector2i(1558, 720)
	await _capture("wide")
	if OS.get_cmdline_user_args().has("--capture-only"):
		get_tree().quit()
		return
	get_tree().root.size = Vector2i(1280, 720)
	builder.simulation_enabled = true
	# Stay open for a person to interact with the real game after capture.


func _capture(label: String) -> void:
	for i: int in range(10):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var result: Error = get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
	var file := FileAccess.open(_directory.path_join(label + ".txt"), FileAccess.WRITE)
	if file:
		file.store_string("Visual-review fixture; real rendered Godot UI. Capture status: %s" % result)
