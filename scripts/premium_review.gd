extends Node
## Visual review of the premium features: tree and garden brush, stats, photo mode and
## settings, on a sandbox city. Uses its own save directory; never player saves.
## Add `--simulate-notch` after `--` for iPhone safe-area insets.

var _directory: String


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("premium-evidence")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var suffix: String = "-notch" if OS.get_cmdline_user_args().has("--simulate-notch") else ""
	var game := preload("res://scenes/main.tscn").instantiate()
	game.get_node("Builder").save_path = _directory.path_join("review-city.json")
	add_child(game)
	await get_tree().process_frame
	var builder: Node3D = game.get_node("Builder")
	builder.load_sample()
	game._start()
	if game._story_open:
		game._action("story_continue")
	builder.simulation_enabled = false
	for i: int in range(14):
		builder.economy.step(builder.map)
		CityStats.record(builder.map, builder.economy)
		builder.map.population = mini(builder.map.population + 7, builder.economy.housing_capacity)
		builder.map.cash += 180 * (i % 3)
	game.hud._toast.hide()
	_frame(game, Vector3(0, 0, 0), 60.0, 45.0, -38.0)
	await _capture("dock" + suffix)
	# Trees and gardens: paint a forest, a row of hedges and flower beds on free land.
	game._action("decor")
	game.hud.show_coach()
	var decor: CityDecorations = game.decor
	_paint(decor, CityDecorations.Brush.FOREST, 2, [Vector2(-10, -9), Vector2(-6, -11), Vector2(-11, -5), Vector2(10, 9), Vector2(11, 5)])
	_paint(decor, CityDecorations.Brush.FLOWERS, 0, [Vector2(-3.4, 4.6), Vector2(3.6, -4.4)])
	decor.set_brush(CityDecorations.Brush.HEDGE)
	decor.dab(Vector2(-8, 2.4), Vector2(-11, 2.4))
	decor.set_brush(CityDecorations.Brush.FOREST)
	game._store_decor(true)
	game._sync_decor()
	await _capture("decor-panel" + suffix, 30)
	game.hud.hide_coach()
	game._action("decor_done")
	game.hud._toast.hide()
	_frame(game, Vector3(-7, 0, -6), 34.0, 30.0, -34.0)
	await _capture("decor-forest" + suffix, 30)
	_frame(game, Vector3(0, 0, 0), 60.0, 45.0, -38.0)
	game._action("stats")
	await _capture("stats" + suffix, 20)
	game._action("stats_close")
	if game.get_node_or_null("Daylight") == null:
		# Before the world branch lands: a stand-in with the CityDaylight API, so the
		# photo bar shows its time and weather controls.
		var sky_script := GDScript.new()
		sky_script.source_code = "extends Node\nvar hour: float = 16.5\nvar auto_cycle: bool = true\nvar weather: String = \"clear\"\nfunc set_hour(h: float) -> void:\n\thour = h\nfunc set_weather(kind: String) -> void:\n\tweather = kind\nfunc night_amount() -> float:\n\treturn 0.0\n"
		sky_script.reload()
		var sky := Node.new()
		sky.set_script(sky_script)
		sky.name = "Daylight"
		game.add_child(sky)
	game._action("photo")
	await _capture("photo" + suffix, 40)
	game.view.tilt_camera(-25.0)
	game.view.set_zoom(22.0)
	await _capture("photo-low" + suffix, 40)
	game._action("photo_exit")
	game._action("settings")
	await _capture("settings" + suffix, 20)
	game._action("settings_close")
	game.hud.show_notice("Đã xây công trình · -$120")
	game.hud.show_notice("Đã xây công trình · -$120")
	game.hud.show_notice("Hoàn thành mục tiêu · +$500")
	await _capture("toast-grouped" + suffix, 20)
	get_tree().quit()


func _paint(decor: CityDecorations, brush: int, size: int, spots: Array) -> void:
	decor.set_brush(brush)
	decor.set_size(size)
	for spot: Vector2 in spots:
		for i: int in range(10):
			decor.dab(spot)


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
