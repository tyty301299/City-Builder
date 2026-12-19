class_name LandmarkChecks
extends RefCounted
## World landmarks: fourteen toy miniatures appended to the catalog. They load and
## bake like any building, keep to one cell and a triangle budget, unlock in order
## from early to late campaign, carry Vietnamese names in their own catalog tab, act as
## parks (plus a little tourism), glow with `city_night`, and build, move and demolish
## on sculpted land like everything else.

## Landmark ids in catalog order (after the original structures).
const IDS: Array[String] = ["landmark-windmill", "landmark-pagoda", "landmark-brandenburg", "landmark-pisa",
	"landmark-bigben", "landmark-arc", "landmark-liberty", "landmark-pyramids", "landmark-colosseum",
	"landmark-basil", "landmark-redeemer", "landmark-taj", "landmark-opera", "landmark-eiffel"]
const BUDGET: int = 2500
const MAX_HEIGHT: float = 2.5
const TAB: int = 5

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	var directory: String = ProjectSettings.globalize_path("res://build/test-data/landmarks-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var game: Node3D = preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = directory.path_join("city-v1.json")
	runner.add_child(game)
	await tree.process_frame
	game._action("create_sandbox")
	await tree.process_frame
	b.simulation_enabled = false
	b.feedback.reduced_motion = true
	b.terrain.load_heights(PackedFloat32Array())
	b.sync_terrain_pins(true)
	await tree.process_frame
	var first: int = ModernLookChecks.IDS.size()
	_catalog(b, first)
	_models(b, first)
	_night(b, first)
	await _hud(game, b, first, tree)
	_park_effect(b, first)
	_tourism(b, first)
	await _on_terrain(b, first, tree)
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await tree.process_frame


func _catalog(b: Node3D, first: int) -> void:
	var catalog: Array = b.structures
	var ids: Array[String] = []
	for structure: Structure in catalog:
		ids.append(structure.resource_path.get_file().get_basename())
	_check.call(ids.slice(0, first) == ModernLookChecks.IDS, "existing structure indices are unchanged; landmarks only append to the catalog")
	_check.call(ids.slice(first) == IDS and IDS.size() >= 12, "fourteen landmarks follow the original structures in unlock order")
	var parks: bool = true
	var ordered: bool = true
	var priced: bool = true
	var modest: bool = true
	var previous: Structure = null
	for i: int in range(first, catalog.size()):
		var s: Structure = catalog[i]
		parks = parks and s.kind == CityEconomy.PARK and s.capacity == 0 and s.upgrade_id.is_empty() and CityEconomy.is_landmark(s)
		priced = priced and s.price >= 6000 and s.price <= 40000
		modest = modest and s.upkeep > 0 and s.upkeep <= 15 and s.income > s.upkeep and s.income <= 60 and s.price / (s.income - s.upkeep) >= 300
		if previous != null:
			ordered = ordered and s.unlock_population > previous.unlock_population and s.price > previous.price
		previous = s
	_check.call(parks, "landmarks are parks (kind 4) with no housing capacity or upgrade chain")
	_check.call(ordered, "landmark unlocks and prices rise together through the catalog")
	_check.call(catalog[first].unlock_population >= 100 and catalog[first].unlock_population <= 200 and catalog[catalog.size() - 1].unlock_population >= 3000, "landmark milestones run from early (150 residents) to late campaign (3,000)")
	_check.call(priced, "every landmark costs between $6,000 and $40,000")
	_check.call(modest, "landmarks have modest upkeep and tourism, paying back slowly (300+ cycles)")
	var untouched: bool = true
	for i: int in range(first):
		untouched = untouched and not CityEconomy.is_landmark(catalog[i])
	_check.call(untouched, "no existing structure is mistaken for a landmark")


func _models(b: Node3D, first: int) -> void:
	var catalog: Array = b.structures
	var library: MeshLibrary = b.gridmap.mesh_library
	var bakes: bool = true
	var single: bool = true
	var budget: bool = true
	var fits: bool = true
	var grounded: bool = true
	var hero: bool = true
	var report: PackedStringArray = []
	var home: Mesh = library.get_item_mesh(ModernLookChecks.IDS.find("building-small-a"))
	var home_height: float = home.get_aabb().end.y
	var home_triangles: int = ModernLookChecks.triangles(home)
	for i: int in range(first, catalog.size()):
		var s: Structure = catalog[i]
		var mesh: Mesh = library.get_item_mesh(i)
		bakes = bakes and s.model != null and s.model.resource_path.begins_with("res://models/landmarks/") and mesh != null and mesh.get_surface_count() > 0
		if mesh == null:
			continue
		var count: int = ModernLookChecks.triangles(mesh)
		var box: AABB = mesh.get_aabb()
		single = single and mesh.get_surface_count() == 1 and count == ModernLookChecks.scene_triangles(s.model)
		budget = budget and count <= BUDGET and count >= 300
		fits = fits and box.position.x >= -0.5001 and box.end.x <= 0.5001 and box.position.z >= -0.5001 and box.end.z <= 0.5001
		grounded = grounded and absf(box.position.y) < 0.001 and box.end.y <= MAX_HEIGHT
		hero = hero and box.end.y > home_height and (box.end.y > home_height * 1.4 or count > home_triangles)
		report.append("%s %d/%.2f" % [s.resource_path.get_file().get_basename().trim_prefix("landmark-"), count, box.end.y])
	_check.call(bakes, "every landmark loads its procedural model and bakes into the mesh library")
	_check.call(single, "each landmark bakes to one surface with all its parts (one draw per MultiMesh)")
	_check.call(budget, "landmark triangle budget holds: under 2.5k each (%s)" % ", ".join(report))
	_check.call(fits, "every landmark fits inside its one grid cell")
	_check.call(grounded, "every landmark stands on y = 0 and stays under 2.5 units tall")
	_check.call(hero, "every landmark is the hero of its block: taller than a starter home, and much taller or more detailed")


func _night(b: Node3D, first: int) -> void:
	var catalog: Array = b.structures
	var material: Material = load("res://models/landmarks/landmark_material.tres")
	var shader: Shader = (material as ShaderMaterial).shader if material is ShaderMaterial else null
	_check.call(shader != null and shader.code.contains("global uniform float city_night") and shader.code.contains("EMISSION = v_glow * city_night"), "the landmark material glows only through the shared city_night global")
	var shared: bool = true
	var flood: bool = true
	var lights: bool = true
	for i: int in range(first, catalog.size()):
		var mesh: Mesh = b.gridmap.mesh_library.get_item_mesh(i)
		shared = shared and mesh.surface_get_material(0) == material
		var uvs: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var lit: int = 0
		var glowing: int = 0
		for uv: Vector2 in uvs:
			if absf(uv.x - 4.0) < 0.01 and uv.y > 0.1:
				lit += 1
			elif uv.x > 0.5 and uv.x < 3.5:
				glowing += 1
		flood = flood and lit > uvs.size() / 5
		lights = lights and glowing >= 3
	_check.call(shared, "all landmarks share one material, so they batch and glow together")
	_check.call(flood, "every landmark is floodlit at night (warm wash on its stonework)")
	_check.call(lights, "every landmark has lamps, windows or glass that light up at night")
	var dials: bool = _has_kind(b, first + IDS.find("landmark-bigben"), 3.0, Color("fff4d2"))
	var torch: bool = _has_kind(b, first + IDS.find("landmark-liberty"), 3.0, Color("ffbe4d"))
	_check.call(dials and torch, "the clock faces and the torch glow like lamps")


func _has_kind(b: Node3D, item: int, kind: float, color: Color) -> bool:
	var arrays: Array = b.gridmap.mesh_library.get_item_mesh(item).surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for v: int in range(uvs.size()):
		if absf(uvs[v].x - kind) < 0.01 and colors[v].is_equal_approx(color):
			return true
	return false


func _hud(game: Node3D, b: Node3D, first: int, tree: SceneTree) -> void:
	var hud: CanvasLayer = game.hud
	var named: bool = true
	var names: Dictionary = {}
	for id: String in IDS:
		var label: String = str(hud.NAMES.get(id, ""))
		named = named and not label.is_empty()
		names[label] = true
	_check.call(named and names.size() == IDS.size(), "every landmark has its own Vietnamese name")
	_check.call(hud.structure_name(first + IDS.find("landmark-liberty")) == "Tượng Nữ thần Tự do" and hud.structure_name(first + IDS.find("landmark-opera")) == "Nhà hát Opera Sydney", "catalog cards show landmark names with full tone marks")
	_check.call(hud.CATEGORIES[TAB] == "Kỳ quan" and hud.CATEGORY_ICONS.size() == hud.CATEGORIES.size() and ResourceLoader.exists("res://sprites/ui/%s.svg" % hud.CATEGORY_ICONS[TAB]), "the catalog has a Kỳ quan tab with its own icon")
	var grouped: bool = true
	for i: int in range(b.structures.size()):
		var landmark: bool = i >= first
		grouped = grouped and (hud._category_of(i) == TAB) == landmark
		if not landmark:
			grouped = grouped and hud._category_of(i) == hud._category_for(b.structures[i].kind)
	_check.call(grouped, "landmarks sit in the Kỳ quan tab; every other structure keeps its tab")
	hud.open_category(TAB)
	await tree.process_frame
	var shown: bool = true
	var previews: bool = true
	for i: int in range(hud._buttons.size()):
		shown = shown and hud._buttons[i].visible == (i >= first)
		if i >= first:
			previews = previews and hud._previews[i].texture != null
	_check.call(shown and hud._catalog_title.text == "Kỳ quan" and hud._catalog_count.text == "%d công trình" % IDS.size(), "the Kỳ quan tab lists exactly the landmarks")
	_check.call(previews, "every landmark card renders its model thumbnail")
	hud.close_catalog()
	# Campaign locks come from unlock_population, shown by the existing lock chip.
	var campaign := DataMap.new()
	campaign.play_mode = "campaign"
	campaign.peak_population = 200
	hud.update_metrics(campaign, b.economy)
	var windmill: int = first + IDS.find("landmark-windmill")
	var eiffel: int = first + IDS.find("landmark-eiffel")
	_check.call(hud._lock_labels[windmill].text.begins_with("$"), "an unlocked landmark shows its price")
	_check.call(hud._lock_labels[eiffel].text == "3000 dân" and hud._buttons[eiffel].tooltip_text.contains("Mở từ 3000 dân"), "a locked landmark shows the residents it needs")
	hud.update_metrics(b.map, b.economy)
	_check.call(hud._lock_labels[eiffel].text == "Miễn phí", "Sandbox unlocks every landmark for free")


func _park_effect(b: Node3D, first: int) -> void:
	# Sandbox starts with roads at (-1..1, 0); a home and a landmark beside them.
	var home := Vector2i(1, 1)
	var site := Vector2i(1, 3)
	TerrainBuildChecks._build(b, ModernLookChecks.IDS.find("building-small-a"), home)
	b.economy.rebuild(b.snapshot(), b.structures)
	var served_before: bool = b.economy.park_served_cells.has(home)
	var cash: int = b.map.cash
	var item: int = first + IDS.find("landmark-eiffel")
	b.select_structure(item)
	b.selected_cell = Vector3i(site.x, 0, site.y)
	b.has_selection = true
	_check.call(b.selection_error().is_empty(), "Sandbox can place even the last-unlocked landmark")
	b.confirm_selection()
	b.cancel_selection()
	b.economy.rebuild(b.snapshot(), b.structures)
	_check.call(b.gridmap.get_cell_item(Vector3i(site.x, 0, site.y)) == item and b.map.cash == cash, "placing a landmark in Sandbox is free and lands in its cell")
	_check.call(not served_before and b.economy.park_served_cells.has(home) and b.economy.homes_with_park == 1, "a landmark gives the park effect to a neighbouring home")


func _tourism(b: Node3D, first: int) -> void:
	var catalog: Array[Structure] = []
	catalog.assign(b.structures)
	var map := DataMap.new()
	map.play_mode = "campaign"
	map.population = 100
	var orient: int = b.gridmap.get_orthogonal_index_from_basis(Basis(Vector3.UP, PI / 2.0))
	for x: int in range(-1, 3):
		_cell(map, Vector2i(x, 0), 0, orient)
	var economy := CityEconomy.new()
	economy.rebuild(map, catalog)
	var base: int = economy.revenue(map.population)
	var item: int = first + IDS.find("landmark-liberty")
	_cell(map, Vector2i(2, 1), item, 0)
	economy.rebuild(map, catalog)
	_check.call(economy.tourism == catalog[item].income and economy.revenue(map.population) == base + catalog[item].income, "a landmark beside a connected road adds its tourism income each cycle")
	_check.call(economy.revenue(0) == 0, "no residents means no tourists")
	map.structures.pop_back()
	_cell(map, Vector2i(6, 6), item, 0)
	economy.rebuild(map, catalog)
	_check.call(economy.tourism == 0 and economy.revenue(map.population) == base, "a landmark off the road network brings no tourism")


static func _cell(map: DataMap, at: Vector2i, item: int, orientation: int) -> void:
	var cell := DataStructure.new()
	cell.position = at
	cell.structure = item
	cell.orientation = orientation
	map.structures.append(cell)


func _on_terrain(b: Node3D, first: int, tree: SceneTree) -> void:
	var land: CityTerrain = b.terrain
	var view: CityStructuresView = b.structures_view
	for _k: int in range(30):
		land.apply_brush(CityTerrain.Tool.RAISE, Vector2(-6.0, -6.0), 4.0, 2.0, 0.05)
	var slope := Vector2i(-6, -5)
	var item: int = first + IDS.find("landmark-bigben")
	_check.call(land.cell_range(slope).y - land.cell_range(slope).x > 0.2 and b.site_error(slope, item).is_empty(), "a landmark can be sited on a hillside")
	TerrainBuildChecks._build(b, item, slope)
	await tree.process_frame
	var pad: float = view.cell_y(slope)
	_check.call(b.gridmap.get_cell_item(Vector3i(slope.x, 0, slope.y)) == item and land.is_flat(slope, 0.001) and pad > 0.1, "a landmark on a hill levels its own pad")
	_check.call(is_equal_approx(TerrainBuildChecks._instance_y(view, item, slope), pad) and TerrainBuildChecks._counts_match(b), "the structures view draws the landmark standing on its pad")
	# Move it one cell along the hill, then demolish it.
	var target := slope + Vector2i(1, 0)
	b.selected_cell = Vector3i(slope.x, 0, slope.y)
	b.has_selection = true
	b.begin_move()
	b.selected_cell = Vector3i(target.x, 0, target.y)
	b.has_selection = true
	b.confirm_selection()
	b.cancel_selection()
	await tree.process_frame
	_check.call(b.gridmap.get_cell_item(Vector3i(slope.x, 0, slope.y)) == -1 and b.gridmap.get_cell_item(Vector3i(target.x, 0, target.y)) == item, "a landmark moves to a new cell on the hill")
	_check.call(is_equal_approx(TerrainBuildChecks._instance_y(view, item, target), view.cell_y(target)) and TerrainBuildChecks._counts_match(b), "the moved landmark is drawn on its new pad")
	b.set_mode(b.Mode.DEMOLISH)
	b.selected_cell = Vector3i(target.x, 0, target.y)
	b.has_selection = true
	b.confirm_selection()
	b.cancel_selection()
	await tree.process_frame
	_check.call(b.gridmap.get_cell_item(Vector3i(target.x, 0, target.y)) == -1 and view.instance_count(item) == 0 and TerrainBuildChecks._counts_match(b), "demolishing a landmark removes it from the map and the drawing")
	_check.call(b.save_city(true) == OK and b.load_city() and b.gridmap.get_cell_item(Vector3i(1, 0, 3)) == first + IDS.find("landmark-eiffel") and TerrainBuildChecks._counts_match(b), "a city with landmarks saves and reloads them by id")
