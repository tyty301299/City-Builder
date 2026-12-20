class_name TerrainBuildChecks
extends RefCounted
## Structures on sculpted land: the drawing mirrors the GridMap at pad height, pads
## level, water refuses buildings, roads keep their grade, bridges record decks and
## nothing is rebuilt on plain simulation ticks.

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	var directory: String = ProjectSettings.globalize_path("res://build/test-data/terrain-build-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = directory.path_join("city-v1.json")
	runner.add_child(game)
	await tree.process_frame
	game._action("create_sandbox")
	await tree.process_frame
	b.simulation_enabled = false
	b.feedback.reduced_motion = true
	var land: CityTerrain = b.terrain
	# New cities start on generated hills; these checks begin from flat land.
	land.load_heights(PackedFloat32Array())
	b.sync_terrain_pins(true)
	await tree.process_frame
	var view: CityStructuresView = b.structures_view
	_check.call(view != null and not b.gridmap.visible and view.road_mesh_count() > 0, "the GridMap only holds data; the structures view draws the city")

	# Flat land behaves exactly as before: no earthworks, everything at y = 0.
	_build(b, 7, Vector2i(3, 2))
	_check.call(land.is_flat_map() and is_zero_approx(view.cell_y(Vector2i(3, 2))) and _instance_y(view, 7, Vector2i(3, 2)) == 0.0, "building on flat land moves no land and stands at y = 0")
	_check.call(_counts_match(b), "drawn copies match the GridMap cell for cell")

	# A house on a slope gets a level pad at the cell's mean, snapped to 5 cm.
	for _k: int in range(30):
		land.apply_brush(CityTerrain.Tool.RAISE, Vector2(8.0, 8.0), 4.0, 2.0, 0.05)
	var slope := Vector2i(6, 8)
	var natural: float = land.cell_height(slope)
	_check.call(land.cell_range(slope).y - land.cell_range(slope).x > 0.3 and b.site_error(slope, 7).is_empty(), "a sloped cell can be built on (it will be levelled)")
	_build(b, 7, slope)
	var pad: float = view.cell_y(slope)
	_check.call(b.gridmap.get_cell_item(Vector3i(slope.x, 0, slope.y)) == 7 and land.is_flat(slope, 0.001) and absf(pad - natural) <= 0.05 and is_equal_approx(snappedf(pad, 0.05), pad), "a house levels its cell into a flat pad at its mean height")
	_check.call(is_equal_approx(_instance_y(view, 7, slope), pad) and land.is_pinned(CityTerrain.cell_samples(slope).position.x + 2, CityTerrain.cell_samples(slope).position.y + 2), "the drawn house stands on its pad and the pad is pinned")
	var ring: float = land.height_at(slope.x - 1.25, slope.y)
	_check.call(absf(ring - pad) < absf(land.height_at(slope.x - 2.5, slope.y) - pad) + 0.001, "the pad eases into the land around it")
	var before: PackedFloat32Array = _cell_samples(land, slope)
	_build(b, 8, slope + Vector2i(1, 0))
	_check.call(before == _cell_samples(land, slope), "levelling a neighbour never moves a built pad, shared edge included")
	_check.call(land.is_flat(slope + Vector2i(1, 0), 0.001) and is_equal_approx(view.cell_y(slope + Vector2i(1, 0)), pad), "a house beside a pad lines up with it")

	# A cell wedged between two built pads far apart in height is refused.
	_build(b, 7, Vector2i(-10, 6))
	land.flatten_cell(Vector2i(-8, 6), 2.0)
	_build(b, 7, Vector2i(-8, 6))
	b.select_structure(7)
	b.selected_cell = Vector3i(-9, 0, 6)
	b.has_selection = true
	_check.call(b.selection_error() == BuildRules.CLIFF_ERROR, "a pad that would leave a cliff against built neighbours is refused")

	# Water: no houses, roads become bridges.
	for x: int in range(-14, -2):
		for _k: int in range(10):
			land.apply_brush(CityTerrain.Tool.WATER, Vector2(float(x), -8.0), 1.2, 2.0, 0.05)
	var wet := Vector2i(-6, -8)
	_check.call(land.is_water_cell(wet), "the water brush dug a canal")
	var used: int = b.gridmap.get_used_cells().size()
	b.select_structure(7)
	b.selected_cell = Vector3i(wet.x, 0, wet.y)
	b.has_selection = true
	_check.call(b.selection_error() == BuildRules.WATER_ERROR, "houses on water are refused with a clear message")
	b.confirm_selection()
	_check.call(b.gridmap.get_used_cells().size() == used, "a refused water cell stays empty")
	b.cancel_selection()
	_road(b, Vector2i(-6, -12), Vector2i(-6, -3))
	var deck: Variant = land.decks.get(wet)
	_check.call(deck != null and float(deck) >= land.water_level + CityGroundworks.BRIDGE_CLEARANCE - 0.001, "a road over water becomes a bridge with its deck recorded")
	_check.call(deck != null and is_equal_approx(land.surface_y(wet.x + 0.2, wet.y - 0.3), float(deck)) and land.height_at(wet.x, wet.y) < land.water_level, "cars ride the deck while the canal stays dug below")
	_check.call(view.bridge_mesh().mesh != null and view.bridge_mesh().mesh.get_aabb().position.y < land.water_level, "bridges are drawn with pillars down into the water")
	var ramp := Vector2i(-6, -10)
	while land.decks.has(ramp):
		ramp.y -= 1
	var ramp_corners: PackedFloat32Array = view.corners(ramp)
	_check.call(absf(maxf(ramp_corners[2], ramp_corners[3]) - float(deck)) < 0.01, "the land road ramps up to meet the deck without a step")

	# Roads climb a steep hill within the grade limit and without cracks.
	for _k: int in range(40):
		land.apply_brush(CityTerrain.Tool.RAISE, Vector2(4.0, -2.0), 3.0, 3.0, 0.05)
	var steep: float = 0.0
	for x: int in range(0, 9):
		steep = maxf(steep, absf(land.cell_height(Vector2i(x + 1, -2)) - land.cell_height(Vector2i(x, -2))))
	_road(b, Vector2i(0, -2), Vector2i(9, -2))
	var worst: float = 0.0
	var crack: float = 0.0
	var patch: float = 0.0
	for x: int in range(0, 9):
		var here := Vector2i(x, -2)
		var next := Vector2i(x + 1, -2)
		worst = maxf(worst, absf(CityGroundworks.road_center(land, next) - CityGroundworks.road_center(land, here)))
		var a: PackedFloat32Array = view.corners(here)
		var c: PackedFloat32Array = view.corners(next)
		crack = maxf(crack, maxf(absf(a[1] - c[0]), absf(a[3] - c[2])))
		patch = maxf(patch, absf(land.height_at(x, -2.0) - (a[0] + a[1] + a[2] + a[3]) * 0.25))
	_check.call(steep > 0.6 and worst <= CityGroundworks.ROAD_GRADE + 0.01, "a road over a steep hill is cut and filled to a gentle grade")
	_check.call(crack < 0.001, "neighbouring road cells share their corner heights (no cracks)")
	_check.call(patch < 0.01 and land.is_pinned(CityTerrain.cell_samples(Vector2i(4, -2)).position.x + 2, CityTerrain.cell_samples(Vector2i(4, -2)).position.y + 2), "the land under a road is its bilinear patch and is pinned")
	_check.call(_counts_match(b), "drawn road tiles and buildings still match the GridMap")

	# Plain simulation seconds never rebuild the drawing.
	var rebuilds: int = view.rebuilds
	b.simulation_enabled = true
	for _k: int in range(6):
		b._process(1.0)
	b.simulation_enabled = false
	await tree.process_frame
	_check.call(view.rebuilds == rebuilds, "simulation ticks rebuild no structure meshes")

	# The selector and ghosts never sink into hills.
	b.select_structure(7)
	b.selected_cell = Vector3i(9, 0, 8)
	b.has_selection = true
	b._update_selector()
	_check.call(b.selector.position.y >= land.cell_range(Vector2i(9, 8)).y - 0.001, "the build ghost sits on the hill, never inside it")
	b.cancel_selection()

	# Pop hides the drawn building while its copy springs, then shows it again.
	b.feedback.reduced_motion = false
	b.feedback.set_animation_active(true)
	b.feedback.placed(slope)
	_check.call(view.is_cell_hidden(slope), "the placement pop hides the real building under its springing copy")
	b.feedback.clear_effects()
	_check.call(not view.is_cell_hidden(slope), "clearing effects always shows the building again")
	b.feedback.reduced_motion = true

	# Move, upgrade and demolish keep the drawing in step and unpin the land.
	var road_cell := Vector2i(4, -2)
	var road_land: PackedFloat32Array = _cell_samples(land, road_cell)
	b.has_selection = true
	b.selected_cell = Vector3i(road_cell.x, 0, road_cell.y)
	b.set_mode(b.Mode.DEMOLISH)
	b.confirm_selection()
	var centre: Vector2i = CityTerrain.cell_samples(road_cell).position + Vector2i(2, 2)
	_check.call(b.gridmap.get_cell_item(Vector3i(road_cell.x, 0, road_cell.y)) == -1 and not land.is_pinned(centre.x, centre.y) and road_land == _cell_samples(land, road_cell), "demolishing a road unpins its cell and leaves the land as it is")
	b.selected_cell = Vector3i(wet.x, 0, wet.y)
	b.confirm_selection()
	_check.call(not land.decks.has(wet), "demolishing a bridge removes its deck")
	b.set_mode(b.Mode.VIEW)
	_check.call(_counts_match(b), "the drawing follows demolition")
	var deck_count: int = land.decks.size()
	_check.call(b.save_city(true) == OK and b.load_city() and land.decks.size() == deck_count and _counts_match(b), "bridges and the drawing come back the same after save and reload")
	# A brand-new city on natural land settles its starter roads onto the hills.
	b.new_city()
	land.set_pins([], 16.0)
	for _k: int in range(20):
		land.apply_brush(CityTerrain.Tool.RAISE, Vector2(0.6, 0.8), 3.0, 2.0, 0.05)
	var bumpy: bool = not land.is_flat(Vector2i(1, 0), 0.05)
	_check.call(bumpy and b.settle_ground(), "settling a new hilly city moves land under its starter roads")
	var settled: bool = true
	for x: int in range(-1, 2):
		var c: PackedFloat32Array = view.corners(Vector2i(x, 0))
		settled = settled and absf(land.height_at(x, 0.0) - (c[0] + c[1] + c[2] + c[3]) * 0.25) < 0.01 and not land.can_undo()
	_check.call(settled and b.gridmap.get_used_cells().size() == 3 and _counts_match(b), "starter roads lie on their own land patches after settling")
	game.queue_free()
	await tree.process_frame

	# The menu backdrop is drawn the same way and stays a separate map.
	var menu := preload("res://scenes/main.tscn").instantiate()
	menu.get_node("Builder").save_path = directory.path_join("menu/city-v1.json")
	runner.add_child(menu)
	await tree.process_frame
	var showcase: GridMap = menu.get_node("MenuShowcase")
	var drawing: CityStructuresView = showcase.get_node("Structures")
	var houses: int = showcase.get_used_cells_by_item(7).size()
	_check.call(showcase.mesh_library == null and drawing != null and drawing.instance_count(7) == houses and houses > 0, "the menu city is drawn by its own structures view")
	menu.queue_free()
	await tree.process_frame


static func _build(b: Node3D, item: int, cell: Vector2i) -> void:
	b.select_structure(item)
	b.selected_cell = Vector3i(cell.x, 0, cell.y)
	b.has_selection = true
	b.confirm_selection()
	b.cancel_selection()


static func _road(b: Node3D, start: Vector2i, finish: Vector2i) -> void:
	b.begin_road()
	b.preview_road(start, finish)
	b.confirm_selection()
	b.cancel_selection()


static func _cell_samples(land: CityTerrain, cell: Vector2i) -> PackedFloat32Array:
	var rect: Rect2i = CityTerrain.cell_samples(cell)
	var values := PackedFloat32Array()
	for j: int in range(rect.position.y, rect.end.y):
		for i: int in range(rect.position.x, rect.end.x):
			values.append(land.sample(i, j))
	return values


## Where the view placed the drawn copy (headless MultiMeshes cannot be read back).
static func _instance_y(view: CityStructuresView, item: int, cell: Vector2i) -> float:
	if not (view._item_cells.get(item, []) as Array).has(cell):
		return NAN
	return view.drawn_transform(cell).origin.y


static func _counts_match(b: Node3D) -> bool:
	var view: CityStructuresView = b.structures_view
	for item: int in range(b.structures.size()):
		if view.instance_count(item) != b.gridmap.get_used_cells_by_item(item).size():
			return false
	return true
