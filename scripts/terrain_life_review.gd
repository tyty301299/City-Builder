extends Node
## Visual review of life on sculpted land: traffic and walkers on a hill road, a lake
## with water lilies, ducks and a rowboat, and a close look at the shore. Uses its own save
## directory; never the player's saves.
##
## Until the structure renderer lifts road and building meshes onto the land (build
## work), this review draws the city's cells itself on the shaped surface, the way the
## contract describes: roads follow terrain.shape_cell, buildings sit on their pads.

var _directory: String


func _ready() -> void:
	_directory = OS.get_user_data_dir().path_join("terrain-life-evidence")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = _directory.path_join("fixture/city-v1.json")
	add_child(game)
	await get_tree().process_frame
	var map: DataMap = hill_city(b)
	b._apply_map(map)
	game._start()
	b.simulation_enabled = false
	game.hud._toast.hide()
	sculpt_hill_and_lake(b)
	_stand_in_renderer(b)
	b.life.active = true
	b.life.lake_life.flush()
	b.life.reground()
	var view: Node3D = game.view
	# Let the start-up framing finish before pointing the camera.
	for i: int in range(40):
		await get_tree().process_frame
	_look(view, Vector3(6.5, 1.5, 0.5), 13.0, Vector3(-24.0, 12.0, 0.0))
	await _capture("life-hill-road")
	_look(view, Vector3(-8.0, 0.0, -7.5), 14.0, Vector3(-45.0, 45.0, 0.0))
	await _capture("life-lake")
	_look(view, Vector3(-11.0, 0.0, -6.0), 5.5, Vector3(-35.0, 45.0, 0.0))
	await _capture("life-shore")
	_look(view, Vector3(0.0, 0.0, -2.0), 32.0, Vector3(-35.0, 45.0, 0.0))
	await _capture("life-overview")
	b._dirty = false
	b._save_debounce.stop()
	get_tree().quit()


## A small campaign town: a main road running east up and over a hill, homes and
## services on the flat at its west end.
static func hill_city(b: Node3D) -> DataMap:
	var map: DataMap = b._fresh_city("campaign")
	map.structures.clear()
	# The fixture sculpts its own hill and lake on flat land, not on generated terrain.
	map.terrain_heights = PackedFloat32Array()
	map.plot_tier = CityDevelopment.max_tier()
	map.population = 90
	map.peak_population = 90
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		map.completed_objectives.append(str(objective.id))
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		map.seen_stories.append(str(story.id))
	var along_x: int = b.gridmap.get_orthogonal_index_from_basis(Basis(Vector3.UP, PI / 2.0))
	for x: int in range(-6, 12):
		_put(map, Vector2i(x, 0), 1 if x % 4 == 0 else 0, along_x)
	var homes: Array[int] = [7, 8, 9, 10]
	for x: int in range(-5, 1):
		_put(map, Vector2i(x, -1), homes[(x + 5) % homes.size()], 0)
	var facing_south: int = b.gridmap.get_orthogonal_index_from_basis(Basis(Vector3.UP, PI))
	for x: int in range(-3, 1):
		_put(map, Vector2i(x, 1), homes[(x + 7) % homes.size()], facing_south)
	_put(map, Vector2i(-6, 1), 15, 0)
	_put(map, Vector2i(-5, 1), 16, 0)
	return map


## The hill the road climbs, a lake with a long arm and a small pond. Roads are shaped
## along their centre line (no side tilt), as the road builder does.
static func sculpt_hill_and_lake(b: Node3D) -> void:
	var terrain: CityTerrain = b.terrain
	terrain.set_pins([], 16.0)
	for _k: int in range(36):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(7.5, 1.0), 4.6, 2.2, 0.05)
	for _k: int in range(20):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(9.0, 6.0), 3.5, 3.0, 0.05)
	for _k: int in range(12):
		terrain.apply_brush(CityTerrain.Tool.SMOOTH, Vector2(7.5, 2.0), 5.0, 1.0, 0.05)
	for _k: int in range(70):
		terrain.apply_brush(CityTerrain.Tool.WATER, Vector2(-8.0, -8.5), 4.2, 2.0, 0.05)
	for x: int in range(-14, -6):
		for _k: int in range(8):
			terrain.apply_brush(CityTerrain.Tool.WATER, Vector2(float(x), -5.0 + sin(x * 0.6) * 1.2), 1.4, 2.0, 0.05)
	for _k: int in range(40):
		terrain.apply_brush(CityTerrain.Tool.WATER, Vector2(3.0, -9.0), 2.2, 2.0, 0.05)
	for cell: DataStructure in b.map.structures:
		var at: Vector2i = cell.position
		if b.structures[cell.structure].kind == CityEconomy.ROAD:
			var west: float = terrain.height_at(at.x - 0.5, 0.0)
			var east: float = terrain.height_at(at.x + 0.5, 0.0)
			terrain.shape_cell(at, PackedFloat32Array([west, east, west, east]))
		else:
			terrain.flatten_cell(at, terrain.cell_height(at), 0.75)
	b.sync_terrain_pins(true)


## Review-only stand-in for the structure renderer: each cell's mesh, sheared onto the
## plane through its corners (roads) or lifted to its pad (buildings).
static func _stand_in_renderer(b: Node3D) -> void:
	var terrain: CityTerrain = b.terrain
	var gridmap: GridMap = b.gridmap
	gridmap.visible = false
	var holder := Node3D.new()
	holder.name = "TerrainStandIn"
	b.add_child(holder)
	for cell: Vector3i in gridmap.get_used_cells():
		var at := Vector2i(cell.x, cell.z)
		var c: PackedFloat32Array = terrain.cell_corners(at)
		var dx: float = ((c[1] + c[3]) - (c[0] + c[2])) * 0.5
		var dz: float = ((c[2] + c[3]) - (c[0] + c[1])) * 0.5
		var shear := Basis(Vector3(1.0, dx, 0.0), Vector3.UP, Vector3(0.0, dz, 1.0))
		var node := MeshInstance3D.new()
		node.mesh = gridmap.mesh_library.get_item_mesh(gridmap.get_cell_item(cell))
		node.transform = Transform3D(shear * gridmap.get_cell_item_basis(cell), Vector3(cell.x, terrain.cell_height(at), cell.z))
		holder.add_child(node)


static func _look(view: Node3D, centre: Vector3, distance: float, rotation: Vector3) -> void:
	view.stop_motion()
	view.camera_position = centre
	view.position = centre
	view.camera_rotation = rotation
	view.rotation_degrees = rotation
	view.zoom = distance
	view.camera.position = Vector3(0, 0, distance)


static func _put(map: DataMap, point: Vector2i, item: int, orientation: int) -> void:
	var cell := DataStructure.new()
	cell.position = point
	cell.structure = item
	cell.orientation = orientation
	map.structures.append(cell)


func _capture(label: String) -> void:
	for i: int in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
