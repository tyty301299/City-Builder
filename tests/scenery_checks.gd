class_name SceneryChecks
extends RefCounted
## The decorative world never touches the player's map and never blocks building.

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	var directory: String = ProjectSettings.globalize_path("res://build/test-data/scenery-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = directory.path_join("city-v1.json")
	runner.add_child(game)
	await tree.process_frame
	var scenery: CityScenery = game.get_node("Scenery")
	var world: Dictionary = CityScenery._world()
	var inside: int = 0
	var instances: int = 0
	for batch: Dictionary in world.batches:
		var origins: PackedVector3Array = batch.origins
		instances += origins.size()
		for origin: Vector3 in origins:
			if BuildRules.contains(Vector2i(roundi(origin.x), roundi(origin.z))):
				inside += 1
	_check.call(instances > 0 and inside == 0, "countryside props stay outside the buildable land")
	var terrain: AABB = (scenery.get_node("Terrain") as MeshInstance3D).mesh.get_aabb()
	_check.call(terrain.position.x <= -250.0 and terrain.end.x >= 250.0 and terrain.position.z <= -250.0 and terrain.end.z >= 250.0, "terrain reaches past the farthest zoom and pan, so no world edge shows")
	_check.call(world.batches.size() <= 64 and world.batches.filter(func(batch: Dictionary) -> bool: return batch.shadow).size() <= 16, "scenery batches and shadow casters stay bounded for mobile")
	var road: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)]
	var owned: Rect2i = CityDevelopment.bounds(0)
	var starters_ok: bool = true
	for starter: Dictionary in CityScenery.STARTERS:
		for cell: Vector2i in starter.cells:
			starters_ok = starters_ok and owned.has_point(cell) and not road.has(cell)
	_check.call(starters_ok, "starter props sit on owned land beside, never on, the entrance road")
	game._action("create_campaign")
	await tree.process_frame
	var banyan: Node3D = scenery.get_node("Starter_banyan")
	var cells_before: int = b.map.structures.size()
	_check.call(banyan.visible and b.gridmap.get_used_cells().size() == 3, "a fresh campaign shows the starter banyan beside the three entrance roads")
	b.select_structure(7)
	b.selected_cell = Vector3i(-4, 0, -2)
	b.has_selection = true
	b.selection_changed.emit()
	_check.call(b.selection_error().is_empty() and not banyan.visible, "a starter prop never blocks placement and steps aside for the preview")
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(Vector3i(-4, 0, -2)) == 7 and not banyan.visible, "building on a starter cell hides the prop")
	_check.call(b.snapshot().structures.size() == cells_before + 1, "starter props are not part of the saved map")
	b.set_mode(b.Mode.DEMOLISH)
	b.selected_cell = Vector3i(-4, 0, -2)
	b.has_selection = true
	b.confirm_selection()
	b.cancel_selection()
	_check.call(banyan.visible, "clearing the cell brings the starter prop back")
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await tree.process_frame
