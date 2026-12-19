class_name ModernLookChecks
extends RefCounted
## The city's modern Western toy look: procedural building models that still bake for
## the renderer, stable ids and gameplay fields, triangle budgets, upgrades that grow,
## windows that light up with `city_night`, and a car-first traffic mix without hats.

## Structure ids (saves reference these) in catalog order.
const IDS: Array[String] = ["road-straight", "road-straight-lightposts", "road-corner", "road-split", "road-intersection",
	"pavement", "pavement-fountain", "building-small-a", "building-small-b", "building-small-c", "building-small-d",
	"building-garage", "grass", "grass-trees", "grass-trees-tall", "service-power", "service-water"]
## Gameplay fields that must not move with the new look: id -> [kind, price, capacity, upkeep, income, unlock, upgrade].
const FIELDS: Dictionary = {
	"building-small-a": [2, 180, 16, 1, 0, 0, "building-small-b"],
	"building-small-b": [2, 350, 32, 2, 0, 50, "building-small-c"],
	"building-small-c": [2, 600, 50, 3, 0, 100, "building-small-d"],
	"building-small-d": [2, 1000, 80, 5, 0, 150, ""],
	"building-garage": [3, 450, 0, 3, 15, 0, ""],
	"service-power": [5, 800, 200, 8, 0, 0, ""],
	"service-water": [6, 600, 200, 8, 0, 0, ""],
}
## Triangle budgets per modern model (one draw call each).
const BUDGETS: Dictionary = {"building-small-a": 1500, "building-small-b": 1500, "building-small-c": 1500,
	"building-small-d": 3000, "building-garage": 2000, "service-power": 2000, "service-water": 2000}

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	var game: Node3D = preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/modern-look-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await tree.process_frame
	_structures(b)
	_windows(b)
	_kit_palette(b)
	_traffic()
	_residents()
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await tree.process_frame


static func triangles(mesh: Mesh) -> int:
	var count: int = 0
	for surface: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		count += (indices as PackedInt32Array).size() / 3 if indices != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return count


## Triangles in every MeshInstance3D of a scene, before baking.
static func scene_triangles(scene: PackedScene) -> int:
	var root: Node = scene.instantiate()
	var count: int = 0
	for node: Node in [root] + root.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			count += triangles((node as MeshInstance3D).mesh)
	root.free()
	return count


static func _has_node_named(scene: PackedScene, fragment: String) -> bool:
	var root: Node = scene.instantiate()
	var found: bool = false
	for node: Node in root.find_children("*", "", true, false):
		found = found or String(node.name).to_lower().contains(fragment)
	root.free()
	return found


func _structures(b: Node3D) -> void:
	var catalog: Array = b.structures
	var ids: Array[String] = []
	for structure: Structure in catalog:
		ids.append(structure.resource_path.get_file().get_basename())
	_check.call(ids.slice(0, IDS.size()) == IDS, "structure ids and catalog order are unchanged (new items only append), so saves still load")
	var bakes: bool = true
	for item: int in range(catalog.size()):
		var mesh: Mesh = b.gridmap.mesh_library.get_item_mesh(item)
		bakes = bakes and catalog[item].model != null and mesh != null and mesh.get_surface_count() > 0 and triangles(mesh) > 0
	_check.call(bakes, "every structure still loads and bakes into the renderer's mesh library")
	var fields_kept: bool = true
	for id: String in FIELDS:
		var s: Structure = catalog[IDS.find(id)]
		var want: Array = FIELDS[id]
		fields_kept = fields_kept and [s.kind, s.price, s.capacity, s.upkeep, s.income, s.unlock_population, s.upgrade_id] == want
	_check.call(fields_kept, "new models leave kinds, prices, capacity, upkeep, unlocks and upgrade chains untouched")
	var modern: bool = true
	var fits: bool = true
	var grounded: bool = true
	var single: bool = true
	var budgets: bool = true
	var report: PackedStringArray = []
	for id: String in BUDGETS:
		var item: int = IDS.find(id)
		var structure: Structure = catalog[item]
		var mesh: Mesh = b.gridmap.mesh_library.get_item_mesh(item)
		var box: AABB = mesh.get_aabb()
		modern = modern and structure.model.resource_path.begins_with("res://models/modern/")
		fits = fits and box.position.x >= -0.5001 and box.end.x <= 0.5001 and box.position.z >= -0.5001 and box.end.z <= 0.5001
		grounded = grounded and absf(box.position.y) < 0.001
		single = single and mesh.get_surface_count() == 1 and triangles(mesh) == scene_triangles(structure.model)
		var count: int = triangles(mesh)
		budgets = budgets and count <= int(BUDGETS[id]) and count >= 200
		report.append("%s %d" % [id, count])
	_check.call(modern, "homes, the shop and both services use the procedural models in models/modern")
	_check.call(fits, "every new building fits inside its one grid cell")
	_check.call(grounded, "every new building stands on y = 0 at its base")
	_check.call(single, "each building bakes to one surface with all its parts (one draw per MultiMesh)")
	_check.call(budgets, "building triangle budgets hold: houses under 1.5k, apartments under 3k (%s)" % ", ".join(report))
	# Upgrades get visibly bigger: follow the real upgrade chain from the first home.
	var heights: Array[float] = []
	var id: String = "building-small-a"
	while not id.is_empty() and heights.size() < 8:
		var item: int = IDS.find(id)
		heights.append(b.gridmap.mesh_library.get_item_mesh(item).get_aabb().end.y)
		id = catalog[item].upgrade_id
	var rising: bool = heights.size() == 4
	for i: int in range(1, heights.size()):
		rising = rising and heights[i] > heights[i - 1] + 0.1
	_check.call(rising, "the housing upgrade chain grows taller at every step: %s" % str(heights))
	_check.call(heights.size() == 4 and heights[3] >= 1.4, "the last upgrade is a mid-rise apartment block")


func _windows(b: Node3D) -> void:
	var material: Material = ToyMesh.material()
	var shader: Shader = (material as ShaderMaterial).shader if material is ShaderMaterial else null
	_check.call(shader != null and shader.code.contains("global uniform float city_night"), "the shared window material reads the city_night global")
	_check.call(ProjectSettings.has_setting("shader_globals/city_night"), "project declares the city_night shader global")
	var shared: bool = true
	var lit: bool = true
	var shop_lit: bool = false
	for id: String in BUDGETS:
		var mesh: Mesh = b.gridmap.mesh_library.get_item_mesh(IDS.find(id))
		shared = shared and mesh.surface_get_material(0) == material
		var uvs: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var windows: int = 0
		var seeds: Dictionary = {}
		for uv: Vector2 in uvs:
			if uv.x > 0.5:
				windows += 1
				seeds[snappedf(uv.y, 0.0001)] = true
			if id == "building-garage" and absf(uv.x - 2.0) < 0.01:
				shop_lit = true
		lit = lit and windows >= 4 and seeds.size() >= 2
	_check.call(shared, "every building shares one material, so windows cost no extra draw calls")
	_check.call(lit, "every building has night windows with their own seeds (only some light up)")
	_check.call(shop_lit, "shop windows use the brighter shop glow")


## Kenney road and pavement tiles stay, warmed to sit with the new palette.
func _kit_palette(b: Node3D) -> void:
	var mesh: Mesh = b.gridmap.mesh_library.get_item_mesh(IDS.find("road-straight"))
	var material := mesh.surface_get_material(0) as StandardMaterial3D
	_check.call(material != null and material.albedo_texture != null and material.albedo_color.is_equal_approx(CityMeshBaker.KIT_TINT), "Kenney road tiles keep their colormap, tinted to the modern palette")


func _traffic() -> void:
	var cars: int = 0
	var kinds: Dictionary = {}
	for kind: String in CityTraffic.KINDS:
		kinds[kind] = true
		if CityTraffic.CARS.has(kind):
			cars += 1
	_check.call(cars * 2 >= CityTraffic.KINDS.size() and kinds.has("hatch") and kinds.has("suv") and kinds.has("ute"), "the traffic mix is mostly cars: hatchbacks, SUVs and utes")
	_check.call(kinds.has("bus") and kinds.has("bike") and kinds.has("van"), "the traffic mix includes a bus, bicycles and a delivery van")
	_check.call(CityTraffic.KINDS.count("scooter") <= 1, "scooters are rare")
	var no_hats: bool = not _has_node_named(preload("res://models/resident.tscn"), "nonla")
	var lights: bool = true
	var cheap: bool = true
	for kind: String in CityTraffic.MODELS:
		var scene: PackedScene = CityTraffic.MODELS[kind]
		no_hats = no_hats and not _has_node_named(scene, "nonla")
		var mesh: ArrayMesh = ToyMesh.bake(scene)
		var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var glowing: int = 0
		for color: Color in colors:
			if color.a < 0.5:
				glowing += 1
		lights = lights and glowing > 0 and glowing < colors.size() / 4 and mesh.surface_get_material(0) == ToyMesh.material()
		cheap = cheap and mesh.get_surface_count() == 1 and triangles(mesh) <= 400
	_check.call(no_hats, "no nón lá anywhere on residents, riders or drivers")
	_check.call(lights, "every vehicle has head and tail lights that glow with city_night")
	_check.call(cheap, "every vehicle bakes to one surface under 400 triangles")


func _residents() -> void:
	var looks: Dictionary = {}
	var cheap: bool = true
	for index: int in range(CityLife.LOOKS.size()):
		looks[CityLife.look(index)] = true
		var mesh: Mesh = CityLife._person_mesh(index, [])
		cheap = cheap and mesh.get_surface_count() == 1 and triangles(mesh) <= 600
	_check.call(looks.has("jogger") and looks.has("dog") and looks.has("cap") and looks.size() >= 5, "residents vary: casual, cap, long hair, joggers, backpacks and dog walkers")
	_check.call(cheap, "every resident look bakes to one cheap surface")
	var jogger: int = CityLife.LOOKS.find("jogger")
	var shins: Dictionary = CityLife._leg_colors(jogger)
	_check.call(shins.has("LegShin") and not CityLife._leg_colors(0).has("LegShin"), "joggers wear shorts; everyone else wears trousers")
