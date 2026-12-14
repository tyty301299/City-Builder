extends Node
## Native rendered service-layer evidence using an isolated fixture save directory.

var _directory: String


func _ready() -> void:
	_directory = ProjectSettings.globalize_path("res://build/evidence/service-layers")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = _directory.path_join("fixture/city-v1.json")
	add_child(game)
	var map: DataMap = b._fresh_city("sandbox")
	b.active_slot = "sandbox"
	for x: int in range(-3, 5):
		_add(map, Vector2i(x, 0), 0)
	for x: int in range(-2, 5):
		_add(map, Vector2i(x, -1), 7 if x < 2 else 10)
	_add(map, Vector2i(-2, 1), 15)
	_add(map, Vector2i(-1, 1), 16)
	_add(map, Vector2i(0, -3), 13)
	_add(map, Vector2i(4, 3), 7)
	_add(map, Vector2i(4, 2), 0)
	map.population = 80
	map.peak_population = 80
	b._apply_map(map)
	game._start()
	b.simulation_enabled = false
	b.set_process(false)
	game.view.frame_cells(b.gridmap.get_used_cells(), true)
	game.view.focus_cell(Vector2i(1, 0), true)
	game.hud._toast.hide()
	await _capture("overview")
	game._action("services")
	await _capture("roads")
	b.selected_cell = Vector3i(4, 0, 3)
	b.has_selection = true
	b.selection_changed.emit()
	await _capture("disconnected-home")
	b.cancel_selection()
	game._action("service_power")
	await _capture("power-shortage")
	game._action("service_water")
	await _capture("water-shortage")
	b.gridmap.set_cell_item(Vector3i(2, 0, 1), 16)
	b.gridmap.set_cell_item(Vector3i(3, 0, 1), 16)
	b._rebuild_economy()
	b.changed.emit()
	await _capture("water-restored")
	game._action("service_parks")
	await _capture("parks")
	b.selected_cell = Vector3i(4, 0, -1)
	b.has_selection = true
	b.selection_changed.emit()
	await _capture("park-unserved-home")
	game.hud.set_scenic(true)
	await _capture("scenic-clean")
	game.hud.set_scenic(false)
	b._dirty = false
	b._save_debounce.stop()
	if OS.get_cmdline_user_args().has("--capture-only"):
		get_tree().quit()


func _capture(label: String) -> void:
	for i: int in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))


func _add(map: DataMap, point: Vector2i, item: int) -> void:
	# The fixture extends the starter roads without inserting duplicate coordinates.
	for existing: DataStructure in map.structures:
		if existing.position == point:
			existing.structure = item
			return
	var cell := DataStructure.new()
	cell.position = point
	cell.structure = item
	map.structures.append(cell)
