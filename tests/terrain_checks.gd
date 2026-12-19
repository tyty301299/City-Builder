class_name TerrainChecks
extends RefCounted
## Sculptable land: sampling, brushes, pins, undo, save round trip and old saves.

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	var terrain := CityTerrain.new()
	runner.add_child(terrain)
	_check.call(terrain.is_flat_map() and terrain.export_heights().is_empty() and is_zero_approx(terrain.height_at(3.2, -4.7)), "new land starts flat and saves as flat")
	terrain.set_pins([Vector2i(0, 0)], 16.0)
	terrain.begin_stroke()
	for _k: int in range(30):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(4.0, 4.0), 2.5, 2.0, 0.05)
	_check.call(terrain.end_stroke() and terrain.height_at(4.0, 4.0) > 2.5 and terrain.height_at(4.0, 4.0) <= CityTerrain.MAX_HEIGHT, "raise brush lifts the land at the brush centre")
	_check.call(terrain.height_at(4.0, 4.0) > terrain.height_at(5.5, 4.0) and terrain.height_at(5.5, 4.0) > terrain.height_at(7.0, 4.0), "brush falls off smoothly toward its rim")
	var flat_cell: Vector2 = terrain.cell_range(Vector2i(0, 0))
	terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(0.0, 0.0), 3.0, 4.0, 0.5)
	_check.call(is_zero_approx(terrain.cell_range(Vector2i(0, 0)).y) and flat_cell == terrain.cell_range(Vector2i(0, 0)), "built cells are pinned and never move under a brush")
	terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(-15.9, 2.0), 2.0, 4.0, 0.5)
	_check.call(is_zero_approx(terrain.sample(0, 70)), "the land border stays at ground level so it meets the countryside")
	terrain.set_pins([], 4.0)
	var before: float = terrain.height_at(9.0, 9.0)
	terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(9.0, 9.0), 1.5, 4.0, 0.5)
	_check.call(is_equal_approx(before, terrain.height_at(9.0, 9.0)), "land outside the owned plot cannot be sculpted")
	terrain.set_pins([], 16.0)
	terrain.begin_stroke()
	for _k: int in range(40):
		terrain.apply_brush(CityTerrain.Tool.WATER, Vector2(-6.0, -6.0), 2.0, 3.0, 0.05)
	terrain.end_stroke()
	_check.call(terrain.is_water_cell(Vector2i(-6, -6)) and terrain.has_water() and terrain.lake_mesh().visible, "water brush digs below the water level and shows the lake")
	terrain.begin_stroke()
	terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(-9.0, 3.0), 1.5, 4.0, 0.5)
	terrain.end_stroke()
	terrain.flatten_cell(Vector2i(-9, 3), 0.9, 0.0)
	terrain.set_pins([Vector2i(-9, 3)], 16.0)
	terrain.undo()
	_check.call(terrain.is_flat(Vector2i(-9, 3)) and is_equal_approx(terrain.cell_height(Vector2i(-9, 3)), 0.9), "undo never moves land under something built after the stroke")
	terrain.set_pins([], 16.0)
	_check.call(terrain.undo() and not terrain.is_water_cell(Vector2i(-6, -6)) and terrain.height_at(4.0, 4.0) > 2.5, "undo removes the last stroke only")
	terrain.begin_stroke()
	for _k: int in range(60):
		terrain.apply_brush(CityTerrain.Tool.SMOOTH, Vector2(4.0, 4.0), 3.0, 1.0, 0.05)
	terrain.end_stroke()
	_check.call(terrain.height_at(4.0, 4.0) < 2.5, "smooth brush wears a peak down")
	terrain.begin_stroke()
	for _k: int in range(60):
		terrain.apply_brush(CityTerrain.Tool.FLATTEN, Vector2(4.0, 4.0), 2.0, 1.0, 0.05, 0.5)
	terrain.end_stroke()
	_check.call(absf(terrain.height_at(4.0, 4.0) - 0.5) < 0.05, "flatten brush levels land to the picked height")
	terrain.flatten_cell(Vector2i(7, -3), 1.2)
	_check.call(terrain.is_flat(Vector2i(7, -3)) and is_equal_approx(terrain.cell_height(Vector2i(7, -3)), 1.2) and terrain.height_at(8.4, -3.0) < 1.2, "a building pad is flat and eases into the land around it")
	terrain.shape_cell(Vector2i(-4, 5), PackedFloat32Array([0.0, 0.4, 0.0, 0.4]))
	_check.call(absf(terrain.height_at(-4.0, 5.0) - 0.2) < 0.01 and absf(terrain.height_at(-4.5, 5.0)) < 0.01, "a road cell can follow a straight slope")
	var hit: Variant = terrain.raycast(Vector3(4.0, 30.0, 4.0), Vector3(0.0, -1.0, 0.0))
	_check.call(hit is Vector3 and absf((hit as Vector3).y - terrain.height_at(4.0, 4.0)) < 0.02, "taps land on the sculpted surface, not the old flat plane")
	var outside: Variant = terrain.raycast(Vector3(40.0, 10.0, 0.0), Vector3(0.0, -1.0, 0.0))
	_check.call(outside is Vector3 and absf((outside as Vector3).y) < 0.01, "taps outside the land still reach the countryside")
	var text: String = CityTerrain.encode_heights(terrain.heights)
	var decoded: PackedFloat32Array = CityTerrain.decode_heights(text)
	var same: bool = decoded.size() == terrain.heights.size()
	for k: int in range(0, decoded.size(), 7):
		same = same and absf(decoded[k] - terrain.heights[k]) <= 0.006
	_check.call(same and text.length() < 60000, "heights survive the compact save form")
	_check.call(CityTerrain.decode_heights("not terrain").is_empty() and CityTerrain.decode_heights("").is_empty(), "broken terrain text is rejected")
	terrain.queue_free()

	# Whole game: a sculpted city saves, reloads and keeps old v4 saves flat.
	var directory: String = ProjectSettings.globalize_path("res://build/test-data/terrain-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = directory.path_join("city-v1.json")
	runner.add_child(game)
	await tree.process_frame
	game._action("create_sandbox")
	await tree.process_frame
	var land: CityTerrain = b.terrain
	_check.call(land != null and land.land_mesh().visible and game.get_node("Ground").mesh == CityTerrain.grid_mesh(), "the game draws the sculpted land and its edit grid follows it")
	land.apply_brush(CityTerrain.Tool.RAISE, Vector2(-8.0, 8.0), 2.0, 3.0, 0.5)
	land.set_water_level(-0.2)
	var peak: float = land.height_at(-8.0, 8.0)
	_check.call(b.save_city(true) == OK, "a sculpted city saves")
	land.load_heights(PackedFloat32Array())
	_check.call(b.load_city() and absf(b.terrain.height_at(-8.0, 8.0) - peak) < 0.01 and is_equal_approx(b.terrain.water_level, -0.2), "a sculpted city reloads with its hills and water level")
	var document: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	document.erase("terrain")
	document.erase("water_level")
	document.schema_version = 4
	var old: DataMap = SaveStore.decode(document, b.structures)
	_check.call(old != null and old.terrain_heights.is_empty() and is_equal_approx(old.water_level, CityTerrain.DEFAULT_WATER), "v4 saves load as flat land")
	document = SaveStore.encode(b.snapshot(), b.structures)
	document.terrain = "@@@"
	_check.call(SaveStore.decode(document, b.structures) == null, "a save with corrupt terrain is rejected, never half-loaded")
	document = SaveStore.encode(b.snapshot(), b.structures)
	document.water_level = 50
	_check.call(SaveStore.decode(document, b.structures) == null, "a save with an impossible water level is rejected")
	game.queue_free()
	await tree.process_frame
