class_name TerrainLifeChecks
extends RefCounted
## Life on sculpted land: vehicles, walkers, bubbles, coins, overlay and starter props
## follow the terrain; lake life lives only on water and never rebuilds per frame.

const REVIEW := preload("res://scripts/terrain_life_review.gd")

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	var directory: String = ProjectSettings.globalize_path("res://build/test-data/terrain-life-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = directory.path_join("city-v1.json")
	runner.add_child(game)
	await tree.process_frame
	b._apply_map(REVIEW.hill_city(b))
	game._start()
	b.simulation_enabled = false
	REVIEW.sculpt_hill_and_lake(b)
	var terrain: CityTerrain = b.terrain
	var life: CityLife = b.life
	var traffic: CityTraffic = life.traffic
	life.active = true
	life.reduced_motion = false
	b.map.population = 250
	life.update_population(250)
	life.reground()
	_check.call(life.terrain == terrain and traffic.terrain == terrain and life.lake_life.terrain == terrain, "life, traffic and lake life share the builder's terrain")
	_check.call(terrain.height_at(8.0, 0.0) > 1.0 and absf(terrain.height_at(-4.0, 0.0)) < 0.05, "fixture road climbs a sculpted hill from flat land")

	# Vehicles ride the surface, pitch with it and never roll.
	var kinds := {}
	var on_surface: bool = true
	var upright: bool = true
	var pitched_right: bool = true
	var climbed: bool = false
	for frame: int in range(90):
		traffic._process(0.1)
		for car: Dictionary in traffic.cars:
			var node: Node3D = car.node
			var p: Vector3 = node.position
			kinds[car.kind] = true
			on_surface = on_surface and absf(p.y - (terrain.surface_y(p.x, p.z) + CityTraffic.ROAD_HEIGHT)) < 0.002
			upright = upright and absf(node.basis.x.normalized().y) < 0.001
			var grade: float = car.grade
			if absf(grade) > 0.12:
				climbed = true
				pitched_right = pitched_right and signf(node.basis.z.y) == signf(grade)
	_check.call(traffic.cars.size() > 7 and kinds.has("hatch") and kinds.has("suv") and kinds.has("ute") and kinds.has("van") and kinds.has("bike") and kinds.has("bus"), "cars, a delivery van, bicycles and the bus all run on the hill town")
	_check.call(on_surface, "every vehicle rides at the road surface plus its lane height on a sculpted slope")
	_check.call(climbed and pitched_right, "vehicles pitch nose-up uphill and nose-down downhill")
	_check.call(upright, "vehicles never roll on a slope")
	_check.call(traffic.cars.size() <= traffic.capacity() and traffic.cars.size() <= CityTraffic.MAX_CARS, "terrain keeps the vehicle cap")
	var uphill: float = clampf(1.0 - 0.3 * CityTraffic.SLOPE_PACE, CityTraffic.SLOPE_SLOWEST, CityTraffic.SLOPE_FASTEST)
	var steep: float = clampf(1.0 - 2.0 * CityTraffic.SLOPE_PACE, CityTraffic.SLOPE_SLOWEST, CityTraffic.SLOPE_FASTEST)
	_check.call(uphill < 1.0 and uphill > 0.8 and steep >= 0.8 and CityTraffic.SLOPE_FASTEST <= 1.15, "slopes change vehicle pace only subtly")

	# A bridge deck carries vehicles at the deck height.
	var car: Dictionary = traffic.cars[0]
	var spot: Vector3 = (car.node as Node3D).position
	var deck_cell := Vector2i(roundi(spot.x), roundi(spot.z))
	terrain.decks[deck_cell] = 1.75
	traffic.reground()
	_check.call(absf((car.node as Node3D).position.y - (1.75 + CityTraffic.ROAD_HEIGHT)) < 0.002, "vehicles on a bridge deck ride the deck, not the land below")
	terrain.decks.erase(deck_cell)
	traffic.reground()

	# Walkers keep to the kerb on the surface, never floating or sinking.
	var walking: bool = not life.walkers.is_empty()
	for frame: int in range(60):
		life._process(0.1)
		for walker: Dictionary in life.walkers:
			var at: Vector3 = (walker.node as Node3D).position
			var gap: float = at.y - (terrain.surface_y(at.x, at.z) + CityLife.GROUND)
			walking = walking and gap > -0.001 and gap < 0.014
	_check.call(walking, "walkers stay on the sculpted surface at kerb height while they walk")
	life.reduced_motion = true
	var house := Vector2i(-2, -1)
	terrain.flatten_cell(house, 0.9, 0.75)
	life.reground()
	var still: Dictionary = life.walkers[0]
	var rest: Vector3 = (still.node as Node3D).position
	_check.call(absf(rest.y - (terrain.surface_y(rest.x, rest.z) + CityLife.GROUND)) < 0.014, "a still walker re-seats when the land under it changes")
	life.reduced_motion = false

	# Bubbles and coins rise from the roof on top of the pad.
	var bubbles_ok: bool = life._markers.get_child_count() > 0
	for child: Node in life._markers.get_children():
		var bubble := child as Node3D
		var top: float = -INF
		for entry: Array in bubble.get_meta("lift"):
			top = maxf(top, terrain.cell_height(entry[0]) + float(entry[1]))
		bubbles_ok = bubbles_ok and absf(bubble.position.y - (top + 0.12)) < 0.001
	var lifted: bool = false
	for child: Node in life._markers.get_children():
		for entry: Array in (child as Node3D).get_meta("lift"):
			lifted = lifted or entry[0] == house
	_check.call(bubbles_ok and lifted, "warning bubbles float above the roof plus the cell's pad height")
	var coins_ok: bool = not life._earners.is_empty()
	var raised_coin: bool = false
	for i: int in range(life._earner_cells.size()):
		var cell: Vector2i = life._earner_cells[i]
		coins_ok = coins_ok and absf(life._earners[i].y - (terrain.cell_height(cell) + life._earner_roofs[i] + 0.12)) < 0.001
		raised_coin = raised_coin or (cell == house and life._earners[i].y > 0.9 + life._earner_roofs[i])
	_check.call(coins_ok and raised_coin, "coin pops start from the roof on a raised pad")

	# Service overlay symbols sit on the pads.
	var overlay: CityServiceOverlay = game.service_overlay
	overlay.update_view("power", b.map, b.economy, b.structures)
	var symbols_ok: bool = overlay.terrain == terrain and not overlay.entries.is_empty()
	var raised_symbol: bool = false
	for entry: Dictionary in overlay.entries:
		var cell: Vector2i = entry.cell
		var origin: Vector3 = overlay.symbol_transform(entry).origin
		symbols_ok = symbols_ok and absf(origin.y - (terrain.cell_height(cell) + overlay._heights[int(entry.item)] + 0.045)) < 0.001
		raised_symbol = raised_symbol or (cell == house and origin.y > 0.9)
	var slope_tile: Transform3D = overlay._on_land(Vector2i(8, 3), 0.025)
	var corners: PackedFloat32Array = terrain.cell_corners(Vector2i(8, 3))
	var corner_ok: bool = true
	for k: int in range(4):
		var local := Vector3(-0.5 if k % 2 == 0 else 0.5, 0.0, -0.5 if k < 2 else 0.5)
		corner_ok = corner_ok and (slope_tile * local).y >= corners[k] + 0.02
	_check.call(corner_ok and absf(corners[1] - corners[0]) > 0.05, "coverage tiles tilt with a sloped cell and stay above its corners")
	_check.call(symbols_ok and raised_symbol, "service overlay symbols sit on each cell's pad height")
	overlay.update_view("", b.map, b.economy, b.structures)

	# Lake life lives on the water only.
	var lakes: CityLakeLife = life.lake_life
	lakes.flush()
	var pads: MultiMesh = (lakes.get_node("LilyPads") as MultiMeshInstance3D).multimesh
	var ducks: MultiMesh = (lakes.get_node("Ducks") as MultiMeshInstance3D).multimesh
	var wet: bool = pads.instance_count > 0 and lakes.pad_spots.size() == pads.instance_count
	for origin: Vector3 in lakes.pad_spots:
		wet = wet and lakes.depth_at(origin.x, origin.z) >= CityLakeLife.LILY_DEPTH.x - 0.001
	_check.call(wet, "water lilies grow only in shallow water")
	var swimming: bool = ducks.instance_count > 0
	for k: int in range(200):
		lakes._time += 0.37
		lakes._place_paddlers()
		for paddler: Dictionary in lakes.paddlers:
			if paddler.kind == "duck":
				var origin: Vector3 = paddler.at
				swimming = swimming and paddler.afloat and lakes.depth_at(origin.x, origin.z) > 0.03
		for boat: Node3D in [lakes.get_node("Boat0"), lakes.get_node("Boat1")]:
			swimming = swimming and (not boat.visible or lakes.depth_at(boat.position.x, boat.position.z) > 0.2)
	_check.call(swimming and (lakes.get_node("Boat0") as Node3D).visible, "ducks and the rowboat paddle round the big lake and never touch land")
	_check.call(pads.instance_count <= CityLakeLife.MAX_PADS and ducks.instance_count <= CityLakeLife.MAX_DUCKS and lakes.get_child_count() == 3 + CityLakeLife.MAX_BOATS, "lake life is a few bounded batches")
	var same: PackedVector3Array = lakes.pad_spots
	var count: int = pads.instance_count
	lakes.rebuild()
	_check.call(pads.instance_count == count and lakes.pad_spots == same, "lake life spawns the same way from the same land")

	# No rebuild per brush frame: it waits for the land to settle.
	var builds: int = lakes.rebuild_count
	for frame: int in range(8):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(-8.0, -8.5), 2.0, 4.0, 0.05)
		await tree.process_frame
	_check.call(lakes.rebuild_count == builds and lakes.pending(), "lake life does not rebuild while a brush stroke is running")
	await tree.create_timer(CityLakeLife.DEBOUNCE + 0.25).timeout
	_check.call(lakes.rebuild_count == builds + 1 and not lakes.pending(), "lake life rebuilds once after the stroke settles")

	# Filling the lake clears its life.
	terrain.set_pins([], 16.0)
	var dry := terrain.heights.duplicate()
	for k: int in range(dry.size()):
		dry[k] = maxf(dry[k], 0.0)
	terrain.load_heights(dry, terrain.water_level)
	lakes.flush()
	_check.call(pads.instance_count == 0 and ducks.instance_count == 0 and lakes.paddlers.is_empty() and not (lakes.get_node("Boat0") as Node3D).visible, "filling the lake clears its lilies, ducks and boat")
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await tree.process_frame

	# Starter props stand on the land and hide when it floods.
	game = preload("res://scenes/main.tscn").instantiate()
	b = game.get_node("Builder")
	b.save_path = directory.path_join("city-v1.json")
	runner.add_child(game)
	await tree.process_frame
	game._action("create_campaign")
	await tree.process_frame
	terrain = b.terrain
	terrain.set_pins([], 16.0)
	var stall: Node3D = game.get_node("Scenery/Starter_tea_stall")
	var banyan: Node3D = game.get_node("Scenery/Starter_banyan")
	for frame: int in range(10):
		terrain.apply_brush(CityTerrain.Tool.RAISE, Vector2(2.0, -1.0), 0.9, 2.0, 0.05)
	await tree.process_frame
	var low: float = terrain.height_at(2.0, -1.0)
	for offset: Vector2 in [Vector2(0.3, 0.0), Vector2(-0.3, 0.0), Vector2(0.0, 0.3), Vector2(0.0, -0.3)]:
		low = minf(low, terrain.height_at(2.0 + offset.x, -1.0 + offset.y))
	_check.call(low > 0.3 and absf(stall.position.y - (low - 0.02)) < 0.001 and stall.visible, "starter props stand on raised land")
	_check.call(banyan.visible, "a dry starter prop stays visible")
	for frame: int in range(40):
		terrain.apply_brush(CityTerrain.Tool.WATER, Vector2(2.5, -2.5), 1.6, 3.0, 0.05)
	await tree.process_frame
	_check.call(not banyan.visible and terrain.is_water_cell(Vector2i(2, -2)), "starter props hide when their cell is under water")
	terrain.load_heights(PackedFloat32Array())
	await tree.process_frame
	_check.call(banyan.visible and absf(banyan.position.y + 0.02) < 0.001, "drained land brings the starter prop back at ground level")
	var world: Dictionary = CityScenery._world()
	var edge: AABB = (game.get_node("Scenery/Terrain") as MeshInstance3D).mesh.get_aabb()
	_check.call(world.terrain == (game.get_node("Scenery/Terrain") as MeshInstance3D).mesh and edge.size.x > 400.0, "the countryside mesh is unchanged by life on the land")
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await tree.process_frame
