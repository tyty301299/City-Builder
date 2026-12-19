extends Node
## Visual review of sculpted land: hills, cliffs, a lake and the edit grid on slopes.
## Uses its own save directory; never the player's saves.

var _directory: String


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("terrain-evidence")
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
	game.hud._toast.hide()
	sculpt_demo(builder.terrain)
	builder.sync_terrain_pins(true)
	game.view.camera_position = Vector3(0, 0, 0)
	game.view.position = game.view.camera_position
	game.view.set_zoom(60.0)
	game.view.camera.position.z = game.view.zoom
	await _capture("terrain-overview")
	game.view.set_zoom(30.0)
	game.view.camera.position.z = game.view.zoom
	game.view.camera_position = Vector3(-6, 0, -6)
	game.view.position = game.view.camera_position
	await _capture("terrain-lake")
	game.view.camera_position = Vector3(6, 0, 6)
	game.view.position = game.view.camera_position
	game.view.camera_rotation.y += 90.0
	game.view.rotation_degrees = game.view.camera_rotation
	await _capture("terrain-hill-rotated")
	builder.set_mode(builder.Mode.BUILD)
	builder.terrain.land_material.set_shader_parameter("brush", Vector3(6.0, 6.0, 2.5))
	await _capture("terrain-edit-grid")
	get_tree().quit()


static func sculpt_demo(terrain: CityTerrain) -> void:
	for _k: int in range(40):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(7.0, 7.0), 4.0, 2.5, 0.05)
	for _k: int in range(25):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(9.5, 4.0), 2.0, 3.0, 0.05)
	for _k: int in range(30):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(-9.0, 9.0), 3.0, 1.5, 0.05)
	for _k: int in range(30):
		terrain.apply_brush(CityTerrain.Tool.FLATTEN, Vector2(-9.0, 9.0), 1.8, 1.0, 0.05, 1.0)
	for _k: int in range(50):
		terrain.apply_brush(CityTerrain.Tool.WATER, Vector2(-6.0, -6.0), 3.2, 2.0, 0.05)
	for x: int in range(-12, 0):
		for _k: int in range(6):
			terrain.apply_brush(CityTerrain.Tool.WATER, Vector2(float(x), -6.0 + sin(x * 0.5) * 1.5), 1.0, 2.0, 0.05)
	for _k: int in range(10):
		terrain.apply_brush(CityTerrain.Tool.SMOOTH, Vector2(7.0, 7.0), 5.0, 1.0, 0.05)


func _capture(label: String) -> void:
	for i: int in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
