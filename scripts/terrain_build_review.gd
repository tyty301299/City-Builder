extends Node
## Visual review of structures on sculpted land: a hillside town with climbing roads,
## a bridge over a dug canal and houses levelled on slopes.
## Uses its own save directory; never the player's saves.

var _directory: String
var _base_turn: float = 0.0


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("terrain-build-evidence")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	game.get_node("Builder").save_path = _directory.path_join("review-city.json")
	add_child(game)
	await get_tree().process_frame
	game._action("create_sandbox")
	await get_tree().process_frame
	var builder: Node3D = game.get_node("Builder")
	builder.simulation_enabled = false
	_base_turn = game.view.camera_rotation.y
	build_demo(builder)
	game.hud._toast.hide()
	builder.cancel_selection()
	await _frame(game, Vector3(3, 0, 0), 46.0, 0.0)
	await _capture("build-overview")
	await _frame(game, Vector3(7, 1.5, 2), 20.0, 0.0)
	await _capture("build-hillside")
	await _frame(game, Vector3(-6, 0, -8), 14.0, 0.0)
	await _capture("build-bridge")
	await _frame(game, Vector3(-6, 0, -8), 14.0, 90.0)
	await _capture("build-bridge-side")
	await _frame(game, Vector3(9, 2.0, 4), 14.0, 180.0)
	await _capture("build-slope-houses")
	await _frame(game, Vector3(10, 2.0, 0), 9.0, 30.0)
	await _capture("build-closeup-road")
	await _frame(game, Vector3(5, 1.0, 0), 9.0, 200.0)
	await _capture("build-closeup-climb")
	builder.begin_road()
	builder.preview_road(Vector2i(13, -6), Vector2i(13, 8))
	await _frame(game, Vector3(11, 1.5, 1), 22.0, 0.0)
	await _capture("build-road-ghost")
	get_tree().quit()


## Hill, canal, roads, a bridge and houses, all through the real build flow.
static func build_demo(builder: Node3D) -> void:
	var terrain: CityTerrain = builder.terrain
	for _k: int in range(45):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(8.0, 3.0), 6.5, 2.0, 0.05)
	for _k: int in range(20):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(11.0, 6.0), 3.0, 2.0, 0.05)
	for _k: int in range(12):
		terrain.apply_brush(CityTerrain.Tool.SMOOTH, Vector2(8.0, 3.0), 7.0, 1.0, 0.05)
	for x: int in range(-15, 4):
		for _k: int in range(10):
			terrain.apply_brush(CityTerrain.Tool.WATER, Vector2(float(x), -8.0 + sin(x * 0.4) * 0.6), 1.1, 2.0, 0.05)
	builder.sync_terrain_pins(true)
	_road(builder, Vector2i(2, 0), Vector2i(14, 0))
	_road(builder, Vector2i(8, -6), Vector2i(8, 10))
	_road(builder, Vector2i(-6, 0), Vector2i(-6, -14))
	_road(builder, Vector2i(-5, -12), Vector2i(4, -12))
	var houses: Array = [[3, 1, 7], [4, 1, 8], [5, 1, 9], [6, 1, 10], [7, 1, 7], [9, 1, 8], [10, 1, 9], [11, 1, 7], [12, 1, 10],
		[3, -1, 8], [5, -1, 7], [6, -1, 11], [7, -1, 9], [9, -1, 7], [10, -1, 13], [12, -1, 8],
		[7, 3, 8], [9, 3, 9], [7, 5, 7], [9, 5, 10], [7, 7, 14], [9, 7, 8], [7, -3, 10], [9, -3, 7], [7, -5, 13],
		[-7, -4, 7], [-5, -4, 8], [-7, -11, 9], [-5, -13, 13], [-1, -11, 10], [1, -13, 7]]
	for entry: Array in houses:
		builder.select_structure(int(entry[2]))
		builder.selected_cell = Vector3i(int(entry[0]), 0, int(entry[1]))
		builder.has_selection = true
		builder.confirm_selection()


static func _road(builder: Node3D, start: Vector2i, finish: Vector2i) -> void:
	builder.begin_road()
	builder.preview_road(start, finish)
	builder.confirm_selection()


func _frame(game: Node, center: Vector3, zoom: float, turn: float) -> void:
	game.view.camera_position = center
	game.view.position = center
	game.view.camera_rotation.y = _base_turn + turn
	game.view.rotation_degrees = game.view.camera_rotation
	game.view.set_zoom(zoom)
	game.view.camera.position.z = game.view.zoom


func _capture(label: String) -> void:
	for i: int in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
