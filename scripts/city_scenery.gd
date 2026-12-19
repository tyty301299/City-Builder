class_name CityScenery
extends Node3D
## Decorative world around and under the city: terrain, river, rice paddies, hills,
## a nhà ống village and the starter props at the entrance. Purely visual: it never
## reads or writes DataMap and never blocks placement. Built once per process from
## a fixed seed and shared by every game instance (MultiMesh where repeated).

const SEED: int = 20261219
const MASK_SIZE: int = 512
const MASK_EXTENT: float = 96.0
const RIVER_CENTER: float = 25.0
const WORLD_EXTENT: float = 260.0
const LAND_RING: float = 16.0
const CHUNK: float = 96.0
## Dirt track: [x, z, half width]. Enters the land from the village and ends at the
## entrance road (-1..1, 0); a second track leaves east over the river bridge.
const TRACK_WEST: Array = [
	[-1.45, 0.0, 0.5], [-6.0, 0.0, 0.52], [-10.0, 0.35, 0.55], [-14.0, 1.35, 0.58], [-17.5, 2.2, 0.66],
	[-22.0, 2.5, 0.9], [-34.0, 2.5, 0.9], [-46.0, 3.0, 0.85], [-58.0, 5.5, 0.7], [-74.0, 9.0, 0.65], [-95.0, 14.0, 0.65]]
const TRACK_EAST: Array = [
	[1.45, 0.0, 0.5], [6.0, 0.0, 0.52], [11.0, -0.7, 0.55], [15.5, -1.5, 0.58], [21.0, -1.6, 0.6],
	[35.0, -1.6, 0.6], [46.0, 0.2, 0.6], [62.0, 4.5, 0.6], [80.0, 9.0, 0.6], [95.0, 11.0, 0.6]]
const VILLAGE := Rect2(-51.0, -9.0, 32.5, 22.0)
## Small hamlets that break up the rice fields.
const HAMLETS: Array[Vector2] = [Vector2(-33, -37), Vector2(6, -45), Vector2(-21, 41), Vector2(10, 36), Vector2(52, -30), Vector2(57, 31), Vector2(-66, 20), Vector2(-64, -25)]
const BRIDGE_Z: float = -1.6
const GATE_X: float = -19.4
## Starter props live on cells near the entrance and hide when a cell is used or
## sinks under a lake; on sculpted land they stand on the ground where they are.
const STARTERS: Array = [
	{"kind": "banyan", "at": Vector2(2.5, -2.5), "cells": [Vector2i(2, -3), Vector2i(3, -3), Vector2i(2, -2), Vector2i(3, -2)]},
	{"kind": "tea_stall", "at": Vector2(2.0, -1.0), "cells": [Vector2i(2, -1)]},
	{"kind": "milestone", "at": Vector2(-2.0, 0.8), "cells": [Vector2i(-2, 1)]},
	{"kind": "bamboo", "at": Vector2(-3.0, 2.0), "cells": [Vector2i(-3, 2)]},
	{"kind": "bang", "at": Vector2(-3.0, -3.0), "cells": [Vector2i(-3, -3)]},
	{"kind": "flowers", "at": Vector2(-1.0, -2.0), "cells": [Vector2i(-1, -2)]},
	{"kind": "flowers", "at": Vector2(-1.0, 2.0), "cells": [Vector2i(-1, 2)]},
	{"kind": "haystack", "at": Vector2(2.0, 2.0), "cells": [Vector2i(2, 2)]},
]
const WALLS: Array[String] = ["edc76a", "8fd3c1", "f0a8a0", "f3e6c8", "a9cfe6", "f2b880", "c9b6e4", "f4f1ea", "c8da8a", "e9a37a"]

static var _cache: Dictionary = {}
static var _segments := PackedVector2Array()

var _builder: Node3D
var _camera: Camera3D
var _sun: DirectionalLight3D
var _environment: Environment
var _terrain_material: ShaderMaterial
var _starters: Array[Dictionary] = []
var _owned_half: float = -1.0
var _zoom: float = -1.0
var _reduced: int = -1
var _showcase: bool = false
var _land: CityTerrain
var _starters_dirty: bool = false


func _ready() -> void:
	var world: Dictionary = _world()
	_terrain_material = ShaderMaterial.new()
	_terrain_material.shader = preload("res://sprites/ground.gdshader")
	_terrain_material.set_shader_parameter("edit_overlay", false)
	_terrain_material.set_shader_parameter("world_mask", world.mask)
	_terrain_material.set_shader_parameter("mask_extent", MASK_EXTENT)
	_terrain_material.set_shader_parameter("river_center", RIVER_CENTER)
	var terrain := MeshInstance3D.new()
	terrain.name = "Terrain"
	terrain.mesh = world.terrain
	terrain.material_override = _terrain_material
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)
	var water := MeshInstance3D.new()
	water.name = "River"
	water.mesh = world.water
	water.material_override = world.water_material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	for batch: Dictionary in world.batches:
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch.multimesh
		node.material_override = world.sway_material if batch.sway else world.material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if batch.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	for single: Dictionary in world.singles:
		var node := MeshInstance3D.new()
		node.mesh = single.mesh
		node.transform = single.transform
		node.material_override = world.single_material
		add_child(node)
	for starter: Dictionary in STARTERS:
		var node := MeshInstance3D.new()
		node.name = "Starter_" + str(starter.kind)
		node.mesh = world.starter_meshes[starter.kind]
		node.position = Vector3(starter.at.x, -0.02, starter.at.y)
		node.scale = Vector3.ONE * (0.8 if starter.kind == "banyan" else 1.0)
		node.material_override = world.single_material
		add_child(node)
		_starters.append({"node": node, "cells": starter.cells, "at": starter.at, "reach": 0.9 if starter.kind == "banyan" else 0.3})
	_builder = get_node_or_null("../Builder")
	_camera = get_node_or_null("../View/Camera")
	_sun = get_node_or_null("../Sun")
	if _camera != null and _camera.environment != null:
		_environment = _camera.environment.duplicate() as Environment
		_camera.environment = _environment
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			# Mac/Android preview renderer grades hotter than iOS Mobile; calm it to match.
			_environment.adjustment_saturation = 0.9
			_environment.adjustment_contrast = 1.0
	if _builder != null:
		_builder.changed.connect(refresh_starters)
		_builder.selection_changed.connect(refresh_starters)
	# The menu backdrop city is added and removed by CityGame; follow it without polling.
	get_parent().child_entered_tree.connect(_on_sibling_changed)
	get_parent().child_exiting_tree.connect(_on_sibling_changed.bind(true))
	_attach_ground.call_deferred()


## The Ground plane is the edit-mode grid; it shares the painted track and paddies.
func _attach_ground() -> void:
	# The Builder makes its terrain in its own _ready, which may run after ours.
	if _builder != null and _land == null:
		_land = _builder.get("terrain") as CityTerrain
		if _land != null:
			_land.changed.connect(_on_terrain_changed)
	var ground := get_node_or_null("../Ground") as MeshInstance3D
	if ground == null:
		return
	for material: Material in [ground.material_override, (ground.mesh as PlaneMesh).material if ground.mesh is PlaneMesh else null]:
		if material is ShaderMaterial:
			(material as ShaderMaterial).set_shader_parameter("world_mask", _world().mask)
			(material as ShaderMaterial).set_shader_parameter("mask_extent", MASK_EXTENT)
			(material as ShaderMaterial).set_shader_parameter("river_center", RIVER_CENTER)
	_recolor_kit_greens()
	refresh_starters()


## The kit's grass and park tiles are mint; tint their greens to the lawn palette.
## Only this game's baked library meshes change, never the shared imported models.
func _recolor_kit_greens() -> void:
	if _builder == null or _builder.gridmap.mesh_library == null:
		return
	var material: ShaderMaterial = _world().kit_grass
	for item: int in range(_builder.structures.size()):
		var structure: Structure = _builder.structures[item]
		if structure.model == null or not structure.model.resource_path.get_file().begins_with("grass"):
			continue
		var mesh := _builder.gridmap.mesh_library.get_item_mesh(item) as ArrayMesh
		if mesh == null:
			continue
		for surface: int in range(mesh.get_surface_count()):
			mesh.surface_set_material(surface, material)


func _on_sibling_changed(node: Node, leaving: bool = false) -> void:
	if node.name == &"MenuShowcase":
		_showcase = not leaving
		refresh_starters.call_deferred()


## Starters sit on brushable land: they follow it live, at most once per frame.
func _on_terrain_changed(_rect: Rect2i) -> void:
	_starters_dirty = true


func _process(_delta: float) -> void:
	if _starters_dirty:
		_starters_dirty = false
		refresh_starters()
	if _camera != null:
		var zoom: float = _camera.position.z
		if absf(zoom - _zoom) > 0.25:
			_zoom = zoom
			_apply_zoom(zoom)
	var reduced: int = 1 if _builder != null and _builder.feedback != null and _builder.feedback.reduced_motion else 0
	if reduced != _reduced:
		_reduced = reduced
		var world: Dictionary = _world()
		(world.sway_material as ShaderMaterial).set_shader_parameter("sway", 0.0 if reduced else 1.0)
		(world.water_material as ShaderMaterial).set_shader_parameter("flow", 0.0 if reduced else 1.0)
		if _land != null:
			# Lakes ripple like the river and rest with it.
			_land.lake_material.set_shader_parameter("flow", 0.0 if reduced else 1.0)


## Fog and shadow range follow the camera distance so the city stays crisp at every
## zoom while the countryside melts into the horizon haze.
func _apply_zoom(zoom: float) -> void:
	if _environment != null:
		_environment.fog_depth_begin = zoom * 1.15 + 10.0
		_environment.fog_depth_end = zoom * 1.6 + 80.0
	if _sun != null:
		_sun.directional_shadow_max_distance = zoom * 1.35 + 14.0


func refresh_starters() -> void:
	if _builder == null:
		return
	# The menu backdrop shows the whole land as owned.
	var owned: float = LAND_RING if _showcase else float(CityDevelopment.plot_size(_builder.map.plot_tier)) / 2.0
	if owned != _owned_half:
		_owned_half = owned
		_terrain_material.set_shader_parameter("owned_half", owned)
	var gridmap: GridMap = _builder.gridmap
	var showcase := get_node_or_null("../MenuShowcase") as GridMap if _showcase else null
	var previewing: bool = _builder.has_selection and _builder.mode in [_builder.Mode.BUILD, _builder.Mode.MOVE, _builder.Mode.UPGRADE]
	for starter: Dictionary in _starters:
		var free: bool = true
		for cell: Vector2i in starter.cells:
			var key := Vector3i(cell.x, 0, cell.y)
			if gridmap.get_cell_item(key) != GridMap.INVALID_CELL_ITEM or (showcase != null and showcase.get_cell_item(key) != GridMap.INVALID_CELL_ITEM) \
					or (previewing and _builder.selected_cell == key):
				free = false
				break
		var node: Node3D = starter.node
		if _land != null:
			var at: Vector2 = starter.at
			var reach: float = starter.reach
			# Rest on the lowest of the centre and a ring around the foot, so a prop on a
			# slope sinks its uphill side a hair rather than floating its downhill side.
			var low: float = _land.height_at(at.x, at.y)
			for offset: Vector2 in [Vector2(reach, 0.0), Vector2(-reach, 0.0), Vector2(0.0, reach), Vector2(0.0, -reach)]:
				low = minf(low, _land.height_at(at.x + offset.x, at.y + offset.y))
			node.position.y = low - 0.02
			for cell: Vector2i in starter.cells:
				if _land.is_water_cell(cell):
					free = false
					break
			if _land.is_underwater(at.x, at.y):
				free = false
		else:
			node.position.y = -0.02
		node.visible = free


static func river_x(z: float) -> float:
	return RIVER_CENTER + 3.5 * sin(z * 0.045 + 0.6) + 1.4 * sin(z * 0.13 + 1.7)


# --- One-time world construction --------------------------------------------------

static func _world() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var noise := FastNoiseLite.new()
	noise.seed = SEED
	noise.frequency = 0.018
	var detail := FastNoiseLite.new()
	detail.seed = SEED + 1
	detail.frequency = 0.05
	var material := ShaderMaterial.new()
	material.shader = preload("res://sprites/scenery.gdshader")
	var sway_material := material.duplicate() as ShaderMaterial
	sway_material.set_shader_parameter("sway", 1.0)
	var single_material := material.duplicate() as ShaderMaterial
	var kit_grass := ShaderMaterial.new()
	kit_grass.shader = preload("res://sprites/kit_grass.gdshader")
	kit_grass.set_shader_parameter("colormap", preload("res://models/Textures/colormap.png"))
	var water_material := ShaderMaterial.new()
	water_material.shader = preload("res://sprites/water.gdshader")
	_cache = {
		"mask": _paint_mask(),
		"terrain": _terrain(noise, detail),
		"water": _river_mesh(),
		"material": material, "sway_material": sway_material,
		"single_material": single_material, "water_material": water_material, "kit_grass": kit_grass,
		"batches": [], "singles": [],
		"starter_meshes": {
			"banyan": _banyan(), "tea_stall": _tea_stall(true), "milestone": _milestone(),
			"bamboo": _bamboo(8, 6), "bang": _bang_tree(), "flowers": _flower_bed(), "haystack": _haystack(),
		},
	}
	_populate(noise, detail)
	return _cache


static func _track_points(track: Array) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for entry: Array in track:
		points.append(Vector3(entry[0], entry[1], entry[2]))
	return points


static func _distance_to_track(point: Vector2) -> float:
	if _segments.is_empty():
		for track: Array in [TRACK_WEST, TRACK_EAST]:
			for i: int in range(track.size() - 1):
				_segments.append(Vector2(track[i][0], track[i][1]))
				_segments.append(Vector2(track[i + 1][0], track[i + 1][1]))
	var best: float = INF
	for i: int in range(0, _segments.size(), 2):
		var a: Vector2 = _segments[i]
		var ab: Vector2 = _segments[i + 1] - a
		var t: float = clampf((point - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, point.distance_squared_to(a + ab * t))
	return sqrt(best)


static func _street_z(x: float) -> float:
	var points: Array[Vector3] = _track_points(TRACK_WEST)
	for i: int in range(points.size() - 1):
		if x <= points[i].x and x >= points[i + 1].x:
			return lerpf(points[i].y, points[i + 1].y, (x - points[i].x) / (points[i + 1].x - points[i].x))
	return 2.5


static func _paint_mask() -> ImageTexture:
	var image := Image.create(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var paddies: Array[Rect2] = [
		Rect2(-48, -64, 70, 44.5), Rect2(-46, 18.6, 66, 46), Rect2(32.5, -64, 50, 128),
		Rect2(-84, -44, 31, 88), Rect2(-48, -19.5, 29, 9.5), Rect2(-46, 14, 27, 4.6)]
	for index: int in range(paddies.size()):
		# G turns the field pattern by 90 degrees so neighbouring areas differ.
		image.fill_rect(_mask_rect(paddies[index]), Color(0, float(index % 2), 1, 0))
	image.fill_rect(_mask_rect(Rect2(-50.5, -0.6, 31.0, 6.4)), Color(0, 0, 0, 1))
	for hamlet: Vector2 in HAMLETS:
		image.fill_rect(_mask_rect(Rect2(hamlet - Vector2(4.5, 3.5), Vector2(9.0, 7.0))), Color(0, 0, 0, 1))
	for track: Array in [TRACK_WEST, TRACK_EAST]:
		var points: Array[Vector3] = _track_points(track)
		for i: int in range(points.size() - 1):
			_paint_segment(image, points[i], points[i + 1])
	return ImageTexture.create_from_image(image)


static func _mask_rect(rect: Rect2) -> Rect2i:
	var scale: float = MASK_SIZE / (MASK_EXTENT * 2.0)
	var start := Vector2i(int((rect.position.x + MASK_EXTENT) * scale), int((rect.position.y + MASK_EXTENT) * scale))
	var finish := Vector2i(int((rect.end.x + MASK_EXTENT) * scale), int((rect.end.y + MASK_EXTENT) * scale))
	start = start.clamp(Vector2i.ONE, Vector2i.ONE * (MASK_SIZE - 2))
	finish = finish.clamp(Vector2i.ONE, Vector2i.ONE * (MASK_SIZE - 2))
	return Rect2i(start, finish - start)


static func _paint_segment(image: Image, a: Vector3, b: Vector3) -> void:
	var texel: float = MASK_EXTENT * 2.0 / MASK_SIZE
	var reach: float = maxf(a.z, b.z) + 1.0
	var low := Vector2(minf(a.x, b.x) - reach, minf(a.y, b.y) - reach)
	var high := Vector2(maxf(a.x, b.x) + reach, maxf(a.y, b.y) + reach)
	var x0: int = clampi(int((low.x + MASK_EXTENT) / texel), 1, MASK_SIZE - 2)
	var x1: int = clampi(int((high.x + MASK_EXTENT) / texel) + 1, 1, MASK_SIZE - 2)
	var y0: int = clampi(int((low.y + MASK_EXTENT) / texel), 1, MASK_SIZE - 2)
	var y1: int = clampi(int((high.y + MASK_EXTENT) / texel) + 1, 1, MASK_SIZE - 2)
	var from := Vector2(a.x, a.y)
	var to := Vector2(b.x, b.y)
	var length_squared: float = maxf(from.distance_squared_to(to), 0.0001)
	for py: int in range(y0, y1):
		for px: int in range(x0, x1):
			var point := Vector2((px + 0.5) * texel - MASK_EXTENT, (py + 0.5) * texel - MASK_EXTENT)
			var t: float = clampf((point - from).dot(to - from) / length_squared, 0.0, 1.0)
			var distance: float = point.distance_to(from.lerp(to, t))
			var value: float = clampf((lerpf(a.z, b.z, t) - distance) / 0.7 + 0.5, 0.0, 1.0)
			if value > 0.0:
				var color: Color = image.get_pixel(px, py)
				if value > color.r:
					color.r = value
					image.set_pixel(px, py, color)


static func _axis(fine_from: float, fine_to: float) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	var v: float = -WORLD_EXTENT
	while v < WORLD_EXTENT:
		values.append(v)
		var a: float = absf(v)
		var step: float = 10.0
		if v >= fine_from and v < fine_to:
			step = 0.9
		elif a < 17.5:
			step = 3.5
		elif a < 62.0:
			step = 2.5
		elif a < 110.0:
			step = 5.0
		v += step
	values.append(WORLD_EXTENT)
	return values


## Insert the land's border lines so the hole for CityTerrain has exact edges.
static func _with_land_edges(values: PackedFloat32Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var edges: Array[float] = [CityTerrain.ORIGIN.x, CityTerrain.ORIGIN.x + CityTerrain.EXTENT]
	for v: float in values:
		while not edges.is_empty() and edges[0] <= v + 0.001:
			if absf(edges[0] - v) > 0.001:
				result.append(edges[0])
			edges.pop_front()
		result.append(v)
	return result


static func height_at(x: float, z: float, noise: FastNoiseLite, detail: FastNoiseLite) -> float:
	var ring: float = maxf(absf(x + 0.5), absf(z + 0.5))
	if ring < 17.6:
		return -0.06
	var radius: float = Vector2(x + 0.5, z + 0.5).length()
	var n: float = noise.get_noise_2d(x, z)
	var to_river: float = absf(x - river_x(z))
	var valley: float = smoothstep(6.0, 22.0, to_river)
	var low_hills: float = smoothstep(44.0, 84.0, radius + n * 26.0) * (2.5 + 5.5 * (detail.get_noise_2d(x, z) + 0.6))
	var mountains: float = smoothstep(105.0, 170.0, radius + n * 30.0) * (9.0 + 12.0 * (noise.get_noise_2d(x * 0.6 + 300.0, z * 0.6) + 0.5))
	var rise: float = maxf(low_hills + mountains, 0.0) * valley
	if rise > 0.0:
		rise *= smoothstep(2.0, 12.0, _distance_to_track(Vector2(x, z)))
	var height: float = -0.06 + rise
	if to_river < 4.0:
		height = lerpf(-0.8, height, smoothstep(1.6, 3.6, to_river))
	return height


static func _terrain(noise: FastNoiseLite, detail: FastNoiseLite) -> ArrayMesh:
	var xs: PackedFloat32Array = _with_land_edges(_axis(15.0, 36.0))
	var zs: PackedFloat32Array = _with_land_edges(_axis(INF, INF))
	var width: int = xs.size()
	var vertices := PackedVector3Array()
	vertices.resize(width * zs.size())
	for j: int in range(zs.size()):
		for i: int in range(width):
			vertices[j * width + i] = Vector3(xs[i], height_at(xs[i], zs[j], noise, detail), zs[j])
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for j: int in range(zs.size()):
		for i: int in range(width):
			var left: Vector3 = vertices[j * width + maxi(i - 1, 0)]
			var right: Vector3 = vertices[j * width + mini(i + 1, width - 1)]
			var back: Vector3 = vertices[maxi(j - 1, 0) * width + i]
			var front: Vector3 = vertices[mini(j + 1, zs.size() - 1) * width + i]
			normals[j * width + i] = (front - back).cross(right - left).normalized()
	var indices := PackedInt32Array()
	var land := Rect2(CityTerrain.ORIGIN, Vector2(CityTerrain.EXTENT, CityTerrain.EXTENT))
	for j: int in range(zs.size() - 1):
		for i: int in range(width - 1):
			# The sculptable land draws itself (CityTerrain); leave an exact hole for it.
			var middle := Vector2((xs[i] + xs[i + 1]) * 0.5, (zs[j] + zs[j + 1]) * 0.5)
			if land.has_point(middle):
				continue
			var a: int = j * width + i
			indices.append_array([a, a + 1, a + width, a + 1, a + width + 1, a + width])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _river_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var z: float = -WORLD_EXTENT
	var row: int = 0
	while z <= WORLD_EXTENT:
		var center: float = river_x(z)
		vertices.append_array([Vector3(center - 3.0, -0.24, z), Vector3(center + 3.0, -0.24, z)])
		uvs.append_array([Vector2(0.0, z), Vector2(1.0, z)])
		normals.append_array([Vector3.UP, Vector3.UP])
		if row > 0:
			var a: int = (row - 1) * 2
			indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
		row += 1
		z += 2.0 if absf(z) < 80.0 else 6.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- Placement --------------------------------------------------------------------

static func _populate(noise: FastNoiseLite, detail: FastNoiseLite) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var meshes: Dictionary = {
		"round": _round_tree(false), "far": _round_tree(true), "bang": _bang_tree(), "palm": _palm(),
		"bamboo": _bamboo(6), "shrub": _shrub(), "haystack": _haystack(), "farmer": _farmer(), "duck": _duck(),
		"boat": _boat(),
	}
	var houses: Array[ArrayMesh] = [_tube_house(2, 1), _tube_house(3, 0), _tube_house(3, 2), _tube_house(4, 0), _tube_house(2, 2), _old_house()]
	var groups: Dictionary = {}
	var add := func(kind: String, position: Vector3, yaw: float, scale: Vector3, tint: Color) -> void:
		if not groups.has(kind):
			groups[kind] = []
		var size: Vector3 = scale * (0.85 if kind in ["round", "bang", "palm", "bamboo"] else 1.0)
		(groups[kind] as Array).append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), position), tint.srgb_to_linear()])
	var blocked := func(point: Vector2, clearance: float) -> bool:
		var ring: float = maxf(absf(point.x + 0.5), absf(point.y + 0.5))
		if ring < 17.0 + clearance:
			return true
		if absf(point.x - river_x(point.y)) < 3.6 + clearance:
			return true
		if _distance_to_track(point) < 1.0 + clearance:
			return true
		if absf(point.x - river_x(BRIDGE_Z)) < 5.5 and absf(point.y - BRIDGE_Z) < 2.0 + clearance:
			return true
		return false
	var in_paddy := func(point: Vector2) -> bool:
		for rect: Rect2 in [Rect2(-48, -64, 70, 44.5), Rect2(-46, 18.6, 66, 46), Rect2(32.5, -64, 50, 128), Rect2(-84, -44, 31, 88), Rect2(-48, -19.5, 29, 9.5), Rect2(-46, 14, 27, 4.6)]:
			if rect.grow(0.6).has_point(point):
				return true
		return false
	var greens: Array[Color] = [Color("ffffff"), Color("e6f2d0"), Color("f4ffe0"), Color("d9ead0"), Color("fff2d6")]

	# Village of nhà ống along the street, both sides facing it.
	for side: int in [-1, 1]:
		var x: float = -21.2
		while x > -49.5:
			var frontage: float = rng.randf_range(0.85, 1.2)
			if rng.randf() < 0.12:
				x -= rng.randf_range(0.8, 1.6)
				continue
			var center: float = x - frontage * 0.5
			var street: float = _street_z(center)
			var front: float = street + float(side) * 1.2
			var variant: int = rng.randi_range(0, 4) if rng.randf() > 0.12 else 5
			var wall := Color(WALLS[rng.randi_range(0, WALLS.size() - 1)])
			var yaw: float = 0.0 if side < 0 else PI
			var scale := Vector3(frontage, rng.randf_range(0.95, 1.08), rng.randf_range(0.75, 1.0))
			if variant == 5:
				scale.x = frontage * 1.6
				center = x - scale.x * 0.5
			add.call("house%d" % variant, Vector3(center, -0.02, front), yaw, scale, wall)
			x -= scale.x + (0.02 if rng.randf() < 0.8 else rng.randf_range(0.3, 0.7))
			if rng.randf() < 0.22:
				add.call("bang", Vector3(center + rng.randf_range(-0.3, 0.3), 0.0, street + float(side) * 0.95), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.75, 0.95), greens[rng.randi() % greens.size()])
	# Single-storey houses with gardens behind the street, and the bamboo hedge.
	for i: int in range(26):
		var point := Vector2(rng.randf_range(VILLAGE.position.x + 2.0, VILLAGE.end.x - 1.0), rng.randf_range(VILLAGE.position.y + 1.5, VILLAGE.end.y - 1.5))
		var street: float = _street_z(point.x)
		if absf(point.y - street) < 6.2:
			continue
		if i % 3 == 0:
			add.call("house5", Vector3(point.x, -0.02, point.y), (0.0 if point.y < street else PI) + rng.randf_range(-0.1, 0.1), Vector3(rng.randf_range(1.6, 2.2), 1.0, rng.randf_range(0.8, 1.0)), Color(WALLS[rng.randi_range(0, WALLS.size() - 1)]))
		else:
			var kind: String = ["palm", "bang", "round", "palm"][i % 4]
			add.call(kind, Vector3(point.x, 0.0, point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.8, 1.1), greens[i % greens.size()])
	var perimeter: Array[Vector2] = []
	var step: float = 1.9
	var p: float = 0.0
	var size: Vector2 = VILLAGE.size
	while p < (size.x + size.y) * 2.0:
		var point: Vector2
		if p < size.x:
			point = VILLAGE.position + Vector2(p, 0.0)
		elif p < size.x + size.y:
			point = VILLAGE.position + Vector2(size.x, p - size.x)
		elif p < size.x * 2.0 + size.y:
			point = VILLAGE.end - Vector2(p - size.x - size.y, 0.0)
		else:
			point = VILLAGE.end - Vector2(size.x, p - size.x * 2.0 - size.y)
		perimeter.append(point + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)))
		p += step
	for point: Vector2 in perimeter:
		if _distance_to_track(point) < 2.2 or maxf(absf(point.x + 0.5), absf(point.y + 0.5)) < 18.0:
			continue
		add.call("bamboo", Vector3(point.x, 0.0, point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.85, 1.25), greens[rng.randi() % greens.size()])

	# Hamlets: a few houses in a packed-earth yard, fruit trees and bamboo around.
	for hamlet: Vector2 in HAMLETS:
		var houses_here: int = rng.randi_range(3, 5)
		for i: int in range(houses_here):
			var angle: float = TAU * float(i) / float(houses_here) + rng.randf_range(-0.3, 0.3)
			var spot: Vector2 = hamlet + Vector2(cos(angle) * 2.6, sin(angle) * 1.9)
			var kind: String = "house5" if i % 3 != 2 else ["house0", "house4"][rng.randi() % 2]
			var yaw: float = float(rng.randi_range(0, 3)) * PI * 0.5 + rng.randf_range(-0.08, 0.08)
			var footprint := Vector3(rng.randf_range(1.5, 2.0), 1.0, rng.randf_range(0.8, 0.95)) if kind == "house5" else Vector3(1.0, 1.0, 0.8)
			add.call(kind, Vector3(spot.x, -0.02, spot.y), yaw, footprint, Color(WALLS[rng.randi_range(0, WALLS.size() - 1)]))
		for i: int in range(rng.randi_range(9, 13)):
			var angle: float = rng.randf() * TAU
			var spot: Vector2 = hamlet + Vector2(cos(angle) * rng.randf_range(4.6, 6.2), sin(angle) * rng.randf_range(3.6, 5.0))
			if blocked.call(spot, 0.3):
				continue
			var kind: String = ["bamboo", "palm", "bang", "round", "bamboo", "palm"][i % 6]
			add.call(kind, Vector3(spot.x, 0.0, spot.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.85, 1.15), greens[rng.randi() % greens.size()])
		add.call("haystack", Vector3(hamlet.x + rng.randf_range(-1.0, 1.0), -0.04, hamlet.y + rng.randf_range(-0.6, 0.6)), rng.randf() * TAU, Vector3.ONE * 0.9, Color.WHITE)

	# Riverside palms and bamboo, with gaps.
	var z: float = -120.0
	while z < 120.0:
		for bank: int in [-1, 1]:
			if rng.randf() < 0.42:
				var point := Vector2(river_x(z) + float(bank) * rng.randf_range(4.4, 6.4), z + rng.randf_range(-1.0, 1.0))
				if not blocked.call(point, 0.2) or absf(point.x - river_x(point.y)) > 4.0:
					if maxf(absf(point.x + 0.5), absf(point.y + 0.5)) > 17.8 and absf(point.y - BRIDGE_Z) > 2.4:
						var kind: String = "palm" if rng.randf() < 0.55 else "bamboo"
						add.call(kind, Vector3(point.x, 0.0, point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.85, 1.2), greens[rng.randi() % greens.size()])
		z += rng.randf_range(2.2, 4.0)

	# Groves between the fields and around the land, framing the city.
	var groves: Array[Vector2] = [Vector2(-22, -16), Vector2(-24, 19), Vector2(19.5, -20), Vector2(19, 19), Vector2(-30, -26),
		Vector2(8, -24), Vector2(-6, 22), Vector2(40, -22), Vector2(44, 24), Vector2(-62, -8), Vector2(-60, 22), Vector2(14, -38),
		Vector2(-12, -44), Vector2(-28, 40), Vector2(6, 42), Vector2(52, -4), Vector2(36, 48), Vector2(-40, -50), Vector2(22, -52)]
	for grove: Vector2 in groves:
		var count: int = rng.randi_range(6, 13)
		for i: int in range(count):
			var point: Vector2 = grove + Vector2(rng.randfn(0.0, 2.2), rng.randfn(0.0, 2.2))
			if blocked.call(point, 0.4) or VILLAGE.has_point(point):
				continue
			var roll: float = rng.randf()
			var kind: String = "round" if roll < 0.4 else ("bang" if roll < 0.6 else ("palm" if roll < 0.8 else ("bamboo" if roll < 0.92 else "shrub")))
			add.call(kind, Vector3(point.x, height_at(point.x, point.y, noise, detail), point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.85, 1.25), greens[rng.randi() % greens.size()])
		var house_point: Vector2 = grove + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(2.6, 3.4))
		if rng.randf() < 0.5 and not blocked.call(house_point, 1.4) and not in_paddy.call(house_point):
			add.call("house5", Vector3(house_point.x, -0.02, house_point.y), rng.randi_range(0, 3) * PI * 0.5, Vector3(1.8, 1.0, 0.85), Color(WALLS[rng.randi_range(0, WALLS.size() - 1)]))
	# A loose line of shrubs and trees along the land border, not a wall.
	for i: int in range(90):
		var t: float = rng.randf()
		var edge: int = rng.randi_range(0, 3)
		var along: float = lerpf(-19.5, 18.5, t)
		var out: float = rng.randf_range(17.8, 21.0)
		var point: Vector2 = [Vector2(along, -out - 1.0), Vector2(along, out), Vector2(-out - 1.0, along), Vector2(out, along)][edge]
		if blocked.call(point, 0.2) or in_paddy.call(point) or VILLAGE.grow(1.0).has_point(point):
			continue
		var kind: String = "shrub" if rng.randf() < 0.45 else ["round", "bang", "palm"][rng.randi() % 3]
		add.call(kind, Vector3(point.x, 0.0, point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.8, 1.15), greens[rng.randi() % greens.size()])

	# Forests on the hills, simpler trees with distance.
	var gx: float = -140.0
	while gx < 140.0:
		var gz: float = -140.0
		while gz < 140.0:
			var point := Vector2(gx + rng.randf_range(-1.4, 1.4), gz + rng.randf_range(-1.4, 1.4))
			var height: float = height_at(point.x, point.y, noise, detail)
			var forest: float = detail.get_noise_2d(point.x * 1.7 + 50.0, point.y * 1.7)
			if height > 1.2 and forest > -0.15 and point.length() < 138.0 and not blocked.call(point, 1.0):
				var radius: float = point.length()
				var kind: String = "round" if radius < 72.0 else "far"
				var scale: float = rng.randf_range(1.1, 1.6) * (1.0 + clampf((radius - 60.0) / 50.0, 0.0, 1.4))
				add.call(kind, Vector3(point.x, height - 0.1, point.y), rng.randf() * TAU, Vector3.ONE * scale, Color(0.72, 0.8, 0.76) * rng.randf_range(0.82, 1.0))
			gz += 2.8 if point.length() < 80.0 else 6.0
		gx += 2.8 if absf(gx) < 80.0 else 6.0

	# Life in the fields: haystacks, farmers in nón lá and a flock of ducks.
	var straw := [Color("ffffff"), Color("f4e8cc"), Color("fff6dc")]
	for i: int in range(30):
		var point := Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(-60.0, 60.0))
		if not in_paddy.call(point) or blocked.call(point, 0.6) or point.length() > 64.0:
			continue
		add.call("haystack", Vector3(point.x, -0.04, point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.8, 1.15), straw[i % straw.size()])
	var shirts: Array[Color] = [Color("5a7fb0"), Color("d8d2c0"), Color("7a9b6a"), Color("b85c4a"), Color("6c5a8e")]
	for point: Vector2 in [Vector2(-28.5, -22.4), Vector2(-27.2, -24.1), Vector2(-10.5, 24.8), Vector2(-9.0, 26.6), Vector2(8.2, -27.5), Vector2(40.5, 12.4), Vector2(-36.4, 27.2)]:
		add.call("farmer", Vector3(point.x, -0.06, point.y), rng.randf() * TAU, Vector3.ONE, shirts[rng.randi() % shirts.size()])
	for i: int in range(18):
		var point := Vector2(36.0, 18.0) + Vector2(rng.randfn(0.0, 0.9), rng.randfn(0.0, 0.7))
		add.call("duck", Vector3(point.x, -0.06, point.y), rng.randf_range(-0.6, 0.6) + PI * 0.5, Vector3.ONE, Color.WHITE)
	for z_boat: float in [7.5, -16.0, 31.0]:
		add.call("boat", Vector3(river_x(z_boat) + (0.9 if z_boat > 0.0 else -0.8), -0.24, z_boat), atan2(river_x(z_boat + 1.0) - river_x(z_boat), 1.0) + (0.0 if z_boat > 0.0 else PI), Vector3.ONE, Color.WHITE)

	for index: int in range(houses.size()):
		meshes["house%d" % index] = houses[index]
	var shadow_kinds: Array[String] = ["round", "bang", "palm", "bamboo", "house0", "house1", "house2", "house3", "house4", "house5", "haystack", "boat"]
	for kind: String in groups:
		_batch(meshes[kind], groups[kind], shadow_kinds.has(kind), kind in ["round", "bang", "palm", "bamboo", "shrub"])
	var singles: Array = _cache.singles
	singles.append({"mesh": _bridge(), "transform": Transform3D(Basis.IDENTITY, Vector3(river_x(BRIDGE_Z), 0.0, BRIDGE_Z))})
	singles.append({"mesh": _gate(), "transform": Transform3D(Basis.IDENTITY, Vector3(GATE_X, -0.02, _street_z(GATE_X)))})
	singles.append({"mesh": _tea_stall(false), "transform": Transform3D(Basis(Vector3.UP, PI), Vector3(-26.3, -0.02, _street_z(-26.3) - 1.45))})


## Splits instances into spatial chunks so the camera frustum can cull them and only
## nearby chunks cast shadows.
static func _batch(mesh: ArrayMesh, entries: Array, shadow: bool, sway: bool) -> void:
	var chunks: Dictionary = {}
	for entry: Array in entries:
		var origin: Vector3 = (entry[0] as Transform3D).origin
		var key := Vector2i(floori((origin.x + CHUNK * 0.5) / CHUNK), floori((origin.z + CHUNK * 0.5) / CHUNK))
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(entry)
	for key: Vector2i in chunks:
		var list: Array = chunks[key]
		var multimesh := MultiMesh.new()
		var origins := PackedVector3Array()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = mesh
		multimesh.instance_count = list.size()
		for i: int in range(list.size()):
			multimesh.set_instance_transform(i, list[i][0])
			multimesh.set_instance_color(i, list[i][1])
			origins.append((list[i][0] as Transform3D).origin)
		var near: bool = key == Vector2i.ZERO
		(_cache.batches as Array).append({"multimesh": multimesh, "origins": origins, "shadow": shadow and near, "sway": sway})


# --- Low-poly models ---------------------------------------------------------------

static func _round_tree(far: bool) -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	if not far:
		m.cylinder(t, Vector3.ZERO, 0.07, 0.05, 0.5, 5, Color("7a5536"))
		m.blob(t, Vector3(0, 0.82, 0), Vector3(0.46, 0.44, 0.46), Color("4b8a36"), 1.0, false, 3)
		m.blob(t, Vector3(0.16, 1.08, -0.08), Vector3(0.3, 0.3, 0.3), Color("5a9a3e"), 1.0, false, 5)
	else:
		m.blob(t, Vector3(0, 0.7, 0), Vector3(0.55, 0.7, 0.55), Color("3f7a34"), 1.0, false, 9)
	return m.commit()


static func _bang_tree() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.cylinder(t, Vector3.ZERO, 0.07, 0.045, 1.45, 5, Color("6e4b30"))
	m.blob(t, Vector3(0.05, 0.78, 0), Vector3(0.72, 0.13, 0.7), Color("478632"), 1.0, false, 11, -0.4)
	m.blob(t, Vector3(-0.04, 1.08, 0.03), Vector3(0.56, 0.12, 0.55), Color("52933a"), 1.0, false, 12, -0.4)
	m.blob(t, Vector3(0.02, 1.36, -0.02), Vector3(0.36, 0.11, 0.36), Color("5f9f42"), 1.0, false, 13, -0.4)
	return m.commit()


static func _palm() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var base := Vector3.ZERO
	var top := Vector3.ZERO
	for i: int in range(5):
		var lean := Vector3(0.05 * float(i * i) * 0.25, 0.0, 0.0)
		var start := Vector3(lean.x, float(i) * 0.36, 0.0)
		var segment := Transform3D(Basis(Vector3.FORWARD, -0.06 * float(i)), start)
		m.cylinder(segment, Vector3.ZERO, 0.055 - i * 0.004, 0.05 - i * 0.004, 0.38, 5, Color("8a6a48") if i % 2 == 0 else Color("7c5e40"))
		top = segment * Vector3(0, 0.38, 0)
	for i: int in range(6):
		var yaw: float = TAU * float(i) / 6.0 + 0.3
		var frond := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.35), top)
		m.box(frond, Vector3(0, 0.02, -0.28), Vector3(0.16, 0.025, 0.56), Color("4d8c36"), 1.0)
		var tip := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.55), top + Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.35) * Vector3(0, 0, -0.54))
		m.box(tip, Vector3(0, 0.0, -0.2), Vector3(0.12, 0.02, 0.42), Color("5c9c40"), 1.0)
	m.blob(t, top + Vector3(0.0, -0.07, 0.0), Vector3(0.08, 0.06, 0.08), Color("8a6232"), 0.0, false, 1)
	return m.commit()


static func _bamboo(culms: int, sprays: int = 2) -> ArrayMesh:
	var m := SceneryMesh.new()
	for i: int in range(culms):
		var angle: float = TAU * float(i) / float(culms) + 0.5 * float(i % 2)
		var lean: float = 0.18 + 0.1 * float(i % 3)
		var height: float = 1.5 + 0.22 * float((i * 7) % 4)
		var frame := Transform3D(Basis(Vector3.UP, -angle) * Basis(Vector3.FORWARD, -lean), Vector3(cos(angle) * 0.07, 0, sin(angle) * 0.07))
		m.cylinder(frame, Vector3.ZERO, 0.026, 0.016, height, 4, Color("b3c266"))
		# Feathery leaf sprays droop outward from the upper culm.
		var leaf: Vector3 = Vector3(0.14, 0.3, 0.12) if sprays <= 2 else Vector3(0.08, 0.2, 0.07)
		for k: int in range(sprays):
			var along: float = height * (0.68 + 0.3 * float(k) / float(maxi(sprays - 1, 1)))
			var side: float = 1.0 if k % 2 == 0 else -1.0
			var spray := Transform3D(frame.basis * Basis(Vector3.UP, side * 0.6 * float(k)) * Basis(Vector3.FORWARD, -0.5 - 0.5 * float(k) / float(sprays)), frame * Vector3(0, along, 0))
			m.blob(spray, Vector3(0.0, leaf.y * 0.55, 0.0), leaf, Color("8fbb4e") if k % 2 == 0 else Color("a2c65a"), 1.0, false, i * 7 + k)
	m.blob(Transform3D.IDENTITY, Vector3(0, 0.18, 0), Vector3(0.3, 0.24, 0.3), Color("78a845"), 1.0, false, 40, -0.3)
	return m.commit()


static func _shrub() -> ArrayMesh:
	var m := SceneryMesh.new()
	m.blob(Transform3D.IDENTITY, Vector3(0, 0.18, 0), Vector3(0.32, 0.24, 0.3), Color("5f9c3c"), 1.0, false, 4, -0.5)
	m.blob(Transform3D.IDENTITY, Vector3(0.22, 0.14, 0.1), Vector3(0.2, 0.17, 0.2), Color("e0709a"), 0.0, false, 6, -0.5)
	return m.commit()


static func _flower_bed() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.blob(t, Vector3(-0.18, 0.16, -0.12), Vector3(0.26, 0.2, 0.24), Color("5c9b3c"), 0.0, false, 1, -0.5)
	m.blob(t, Vector3(0.16, 0.2, 0.1), Vector3(0.24, 0.24, 0.22), Color("d8558a"), 0.0, false, 2, -0.5)
	m.blob(t, Vector3(0.2, 0.12, -0.24), Vector3(0.15, 0.12, 0.15), Color("f2c14e"), 0.0, false, 3, -0.5)
	m.blob(t, Vector3(-0.22, 0.12, 0.24), Vector3(0.16, 0.13, 0.16), Color("f6f0e6"), 0.0, false, 4, -0.5)
	return m.commit()


static func _haystack() -> ArrayMesh:
	var m := SceneryMesh.new()
	m.blob(Transform3D.IDENTITY, Vector3(0, 0.22, 0), Vector3(0.32, 0.34, 0.32), Color("dcb85e"), 1.0, false, 7, -0.6)
	m.cylinder(Transform3D.IDENTITY, Vector3(0, 0.5, 0), 0.02, 0.012, 0.16, 4, Color("6e5236"))
	return m.commit()


static func _farmer() -> ArrayMesh:
	var m := SceneryMesh.new()
	var bend := Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3.ZERO)
	m.cylinder(Transform3D.IDENTITY, Vector3(0.03, 0, 0), 0.025, 0.025, 0.12, 4, Color("3b3a3a"))
	m.cylinder(Transform3D.IDENTITY, Vector3(-0.03, 0, 0), 0.025, 0.025, 0.12, 4, Color("3b3a3a"))
	m.cylinder(bend, Vector3(0, 0.1, 0), 0.06, 0.05, 0.17, 5, Color("ffffff"), 1.0)
	var head: Vector3 = bend * Vector3(0, 0.31, 0)
	m.blob(Transform3D.IDENTITY, head, Vector3(0.04, 0.045, 0.04), Color("e2b98f"))
	m.cylinder(Transform3D(Basis(Vector3.RIGHT, 0.5), head + Vector3(0, 0.02, 0)), Vector3.ZERO, 0.12, 0.0, 0.08, 8, Color("efe1b5"))
	return m.commit()


static func _duck() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.blob(t, Vector3(0, 0.05, 0), Vector3(0.045, 0.035, 0.07), Color("f7f4ec"), 0.0, false, 1)
	m.blob(t, Vector3(0, 0.1, -0.05), Vector3(0.025, 0.028, 0.025), Color("f7f4ec"), 0.0, false, 2)
	m.box(t, Vector3(0, 0.095, -0.08), Vector3(0.015, 0.01, 0.025), Color("e8a33a"))
	return m.commit()


static func _boat() -> ArrayMesh:
	var m := SceneryMesh.new()
	var hull := Color("6b4a2e")
	var length: float = 1.7
	var segments: int = 8
	m.pivot(Vector3(0, 0.05, 0))
	for i: int in range(segments):
		var z0: float = -length * 0.5 + length * float(i) / segments
		var z1: float = -length * 0.5 + length * float(i + 1) / segments
		var w0: float = 0.22 * pow(sin(PI * float(i) / segments), 0.6)
		var w1: float = 0.22 * pow(sin(PI * float(i + 1) / segments), 0.6)
		var y0: float = 0.12 + 0.1 * pow(absf(z0) / (length * 0.5), 3.0)
		var y1: float = 0.12 + 0.1 * pow(absf(z1) / (length * 0.5), 3.0)
		for side: float in [-1.0, 1.0]:
			m.quad(Vector3(side * w0, y0, z0), Vector3(side * w1, y1, z1), Vector3(side * w1 * 0.5, -0.04, z1), Vector3(side * w0 * 0.5, -0.04, z0), hull)
		m.quad(Vector3(-w0 * 0.85, 0.06, z0), Vector3(w0 * 0.85, 0.06, z0), Vector3(w1 * 0.85, 0.06, z1), Vector3(-w1 * 0.85, 0.06, z1), Color("a27b52"))
	# Bamboo cover (mui thuyền) over the middle.
	m.pivot(Vector3(0, 0.12, 0.05))
	for i: int in range(5):
		var a0: float = PI * float(i) / 5.0
		var a1: float = PI * float(i + 1) / 5.0
		var p0 := Vector3(cos(a0) * 0.2, 0.12 + sin(a0) * 0.2, 0.0)
		var p1 := Vector3(cos(a1) * 0.2, 0.12 + sin(a1) * 0.2, 0.0)
		m.quad(p0 + Vector3(0, 0, -0.25), p1 + Vector3(0, 0, -0.25), p1 + Vector3(0, 0, 0.35), p0 + Vector3(0, 0, 0.35), Color("4e3b29"))
	# Rower with a conical hat at the stern.
	m.cylinder(Transform3D.IDENTITY, Vector3(0, 0.06, 0.6), 0.05, 0.045, 0.2, 5, Color("4f6f9a"))
	m.blob(Transform3D.IDENTITY, Vector3(0, 0.3, 0.6), Vector3(0.04, 0.045, 0.04), Color("e2b98f"))
	m.cylinder(Transform3D.IDENTITY, Vector3(0, 0.32, 0.6), 0.11, 0.0, 0.07, 8, Color("efe1b5"))
	m.cylinder(Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0.08, 0.1, 0.62)), Vector3.ZERO, 0.012, 0.012, 0.55, 4, Color("8a6a48"))
	return m.commit()


## Narrow tube house: front faces local +Z at z = 0, body extends to z = -3.
static func _tube_house(floors: int, roof: int) -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var floor_height: float = 0.54
	var depth: float = 3.0
	var height: float = floor_height * floors
	m.box(t, Vector3(0, height * 0.5, -depth * 0.5), Vector3(0.98, height, depth), Color.WHITE, 1.0)
	var signs: Array[Color] = [Color("d64933"), Color("2f6fb0"), Color("e8b04a"), Color("2f8a57"), Color("c8553d")]
	var shutters: Array[Color] = [Color("3e8e6e"), Color("4d7fa8"), Color("3e8e6e"), Color("8a5a3c")]
	# Ground floor shop: dark opening, goods and a signboard.
	m.box(t, Vector3(0, 0.22, 0.005), Vector3(0.78, 0.42, 0.02), Color("3a3d42"))
	m.box(t, Vector3(-0.2, 0.1, 0.06), Vector3(0.22, 0.18, 0.1), Color(["e8b04a", "8fd3c1", "f0a8a0"][floors % 3]))
	m.box(t, Vector3(0, 0.5, 0.025), Vector3(0.9, 0.12, 0.04), signs[(floors + roof) % signs.size()])
	m.box(t, Vector3(0, 0.6, 0.12), Vector3(0.98, 0.02, 0.24), Color("c9c2b3"))
	for level: int in range(1, floors):
		var y: float = floor_height * level
		m.box(t, Vector3(0, y + 0.02, 0.11), Vector3(0.94, 0.04, 0.22), Color("d8d2c4"))
		m.box(t, Vector3(0, y + 0.13, 0.215), Vector3(0.94, 0.16, 0.015), Color("2e3a36"))
		m.box(t, Vector3(0, y + 0.27, 0.005), Vector3(0.52, 0.4, 0.02), shutters[(level + roof) % shutters.size()])
		m.box(t, Vector3(0, y + 0.27, 0.012), Vector3(0.06, 0.4, 0.02), Color("f4f1ea"))
		m.blob(t, Vector3(-0.36, y + 0.12, 0.13), Vector3(0.09, 0.1, 0.08), Color("4e9a3a"), 0.0, false, level)
		m.blob(t, Vector3(0.36, y + 0.12, 0.13), Vector3(0.08, 0.09, 0.08), Color("e56b8a") if level % 2 == 1 else Color("5aa845"), 0.0, false, level + 9)
	match roof:
		0:
			m.box(t, Vector3(0, height + 0.05, -0.02), Vector3(1.0, 0.1, 0.04), Color.WHITE, 1.0)
			m.box(t, Vector3(0, height + 0.25, -depth * 0.72), Vector3(0.9, 0.5, 1.2), Color.WHITE, 1.0)
			m.gable(t, Vector3(0, height + 0.5, -depth * 0.72), Vector3(1.02, 0.3, 1.36), Color("c8553d"), Color.WHITE, 1.0)
			m.cylinder(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.3, height + 0.17, -depth * 0.35)), Vector3(0, -0.18, 0), 0.1, 0.1, 0.36, 6, Color("cfd4d8"))
			m.blob(t, Vector3(-0.25, height + 0.08, -0.5), Vector3(0.13, 0.12, 0.13), Color("5aa845"), 0.0, false, 31)
		1:
			m.gable(t, Vector3(0, height, -0.75), Vector3(1.08, 0.38, 1.7), Color("c8553d"), Color.WHITE, 1.0)
			m.box(t, Vector3(0, height + 0.05, -depth * 0.72), Vector3(0.98, 0.1, 1.5), Color.WHITE, 1.0)
			m.blob(t, Vector3(0.2, height + 0.12, -2.2), Vector3(0.14, 0.13, 0.14), Color("5aa845"), 0.0, false, 33)
		2:
			var turn := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
			m.gable(turn, Vector3(depth * 0.5 - 0.06, height, 0), Vector3(depth + 0.2, 0.45, 1.06), Color("b8483a"), Color.WHITE, 1.0)
	return m.commit()


## Nhà cấp 4: single storey, tile roof, front veranda with columns.
static func _old_house() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.box(t, Vector3(0, 0.3, -1.0), Vector3(0.98, 0.6, 1.6), Color.WHITE, 1.0)
	m.gable(t, Vector3(0, 0.6, -0.85), Vector3(1.1, 0.42, 2.1), Color("c8553d"), Color.WHITE, 1.0)
	for x: float in [-0.42, 0.0, 0.42]:
		m.box(t, Vector3(x, 0.3, -0.05), Vector3(0.05, 0.6, 0.05), Color("8a5a3c"))
	m.box(t, Vector3(-0.2, 0.24, -0.19), Vector3(0.2, 0.36, 0.02), Color("8a5a3c"))
	m.box(t, Vector3(0.22, 0.3, -0.19), Vector3(0.22, 0.2, 0.02), Color("3e8e6e"))
	m.box(t, Vector3(0, 0.02, -0.05), Vector3(1.0, 0.04, 0.3), Color("c9b48c"))
	return m.commit()


static func _banyan() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var bark := Color("6b5240")
	m.cylinder(t, Vector3.ZERO, 0.32, 0.22, 1.25, 7, bark)
	for i: int in range(6):
		var angle: float = TAU * float(i) / 6.0 + 0.3
		var root := Transform3D(Basis(Vector3.UP, -angle) * Basis(Vector3.FORWARD, 0.75), Vector3(cos(angle) * 0.22, 0.0, sin(angle) * 0.22))
		m.cylinder(root, Vector3.ZERO, 0.1, 0.04, 0.42, 4, bark.darkened(0.1))
	for i: int in range(4):
		var angle: float = TAU * float(i) / 4.0 + 0.7
		var limb := Transform3D(Basis(Vector3.UP, -angle) * Basis(Vector3.FORWARD, 0.95), Vector3(0, 1.0, 0))
		m.cylinder(limb, Vector3.ZERO, 0.12, 0.07, 0.85, 5, bark)
	m.cylinder(t, Vector3(0, 0.62, 0), 0.315, 0.31, 0.1, 7, Color("c8553d"))
	for i: int in range(9):
		var angle: float = TAU * float(i) / 9.0
		var reach: float = 0.55 + 0.35 * float(i % 3) / 2.0
		m.cylinder(t, Vector3(cos(angle) * reach, 0.0, sin(angle) * reach), 0.018, 0.012, 1.55, 3, Color("7d6450"))
	var leaves: Array[Color] = [Color("4f8f3a"), Color("5c9c42"), Color("67a848"), Color("578f3c")]
	var canopy: Array[Vector4] = [Vector4(0, 2.15, 0, 0.95), Vector4(0.85, 1.85, 0.25, 0.75), Vector4(-0.8, 1.9, -0.2, 0.78),
		Vector4(0.2, 1.9, 0.9, 0.72), Vector4(-0.25, 1.95, -0.88, 0.74), Vector4(0.6, 2.35, -0.55, 0.6), Vector4(-0.55, 2.4, 0.5, 0.62)]
	for i: int in range(canopy.size()):
		var c: Vector4 = canopy[i]
		m.blob(t, Vector3(c.x, c.y, c.z), Vector3(c.w * 1.05, c.w * 0.62, c.w), leaves[i % leaves.size()], 0.0, true, i + 50)
	return m.commit()


static func _tea_stall(compact: bool) -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var wood := Color("9a6b44")
	m.box(t, Vector3(0, 0.16, 0), Vector3(0.5, 0.04, 0.3), wood)
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.12, 0.12]:
			m.box(t, Vector3(x, 0.07, z), Vector3(0.03, 0.14, 0.03), wood.darkened(0.2))
	m.cylinder(t, Vector3(-0.12, 0.18, 0.02), 0.035, 0.035, 0.13, 6, Color("d64933"))
	m.cylinder(t, Vector3(0.1, 0.18, -0.04), 0.03, 0.025, 0.06, 6, Color("e8e2d0"))
	for i: int in range(4):
		m.cylinder(t, Vector3(0.05 + 0.02 * i, 0.18, 0.08), 0.012, 0.014, 0.04, 5, Color("e8b04a"))
	var stools: Array[Vector3] = [Vector3(-0.38, 0, 0.0), Vector3(0.38, 0, 0.04), Vector3(-0.1, 0, 0.3), Vector3(0.18, 0, 0.3), Vector3(0.12, 0, -0.32)]
	for i: int in range(stools.size()):
		m.cylinder(t, stools[i], 0.055, 0.065, 0.1, 6, Color("d64933") if i % 3 != 1 else Color("3f7fc4"))
	# Glass cabinet of the vendor and the big umbrella.
	m.box(t, Vector3(-0.3, 0.16, -0.32), Vector3(0.3, 0.32, 0.16), Color("e9f1f2"))
	m.box(t, Vector3(-0.3, 0.33, -0.32), Vector3(0.32, 0.03, 0.18), Color("3f7fc4"))
	if not compact:
		m.box(t, Vector3(0.45, 0.12, -0.3), Vector3(0.5, 0.04, 0.14), wood)
	m.cylinder(t, Vector3(0.0, 0.0, -0.05), 0.015, 0.015, 0.95, 4, Color("d8d2c4"))
	m.pivot(Vector3(0, 0.8, -0.05))
	var panels: int = 8
	for i: int in range(panels):
		var a0: float = TAU * float(i) / panels
		var a1: float = TAU * float(i + 1) / panels
		var color := Color("d64933") if i % 2 == 0 else Color("f4f1ea")
		m.triangle(Vector3(0, 1.02, -0.05), Vector3(cos(a0) * 0.62, 0.82, -0.05 + sin(a0) * 0.62), Vector3(cos(a1) * 0.62, 0.82, -0.05 + sin(a1) * 0.62), color)
	m.pivot(Vector3(0, 1.2, -0.05))
	for i: int in range(panels):
		var a0: float = TAU * float(i) / panels
		var a1: float = TAU * float(i + 1) / panels
		m.triangle(Vector3(0, 1.0, -0.05), Vector3(cos(a0) * 0.62, 0.81, -0.05 + sin(a0) * 0.62), Vector3(cos(a1) * 0.62, 0.81, -0.05 + sin(a1) * 0.62), Color("8a3a2c"))
	return m.commit()


static func _milestone() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.box(t, Vector3(0, 0.03, 0), Vector3(0.3, 0.06, 0.16), Color("bdb6a6"))
	m.box(t, Vector3(0, 0.2, 0), Vector3(0.22, 0.3, 0.1), Color("f6f3ea"))
	m.box(t, Vector3(0, 0.4, 0), Vector3(0.22, 0.1, 0.101), Color("d64933"))
	m.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.45, 0)), Vector3(0, -0.05, 0), 0.11, 0.11, 0.1, 8, Color("d64933"))
	m.box(t, Vector3(0, 0.22, 0.052), Vector3(0.12, 0.025, 0.004), Color("2e3a36"))
	m.box(t, Vector3(0, 0.17, 0.052), Vector3(0.08, 0.025, 0.004), Color("2e3a36"))
	return m.commit()


static func _bridge() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var deck := Color("d9d0bd")
	var rail := Color("c8553d")
	var half: float = 4.6
	var rise: float = 0.42
	var steps: int = 8
	for i: int in range(steps):
		var x0: float = -half + 2.0 * half * float(i) / steps
		var x1: float = -half + 2.0 * half * float(i + 1) / steps
		var y0: float = rise * sin(PI * float(i) / steps)
		var y1: float = rise * sin(PI * float(i + 1) / steps)
		var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0.0)
		var frame := Transform3D(Basis(Vector3.BACK, atan2(y1 - y0, x1 - x0)), mid)
		m.box(frame, Vector3(0, 0.0, 0), Vector3(x1 - x0 + 0.02, 0.1, 1.3), deck)
		for side: float in [-0.62, 0.62]:
			m.box(frame, Vector3(0, 0.24, side), Vector3(x1 - x0 + 0.02, 0.05, 0.06), rail)
			m.box(t, Vector3(x0, y0 + 0.13, side), Vector3(0.06, 0.24, 0.06), rail.lightened(0.15))
	for x: float in [-1.6, 1.6]:
		m.box(t, Vector3(x, -0.3, 0), Vector3(0.3, 0.8, 1.0), Color("b8ae9a"))
	return m.commit()


## Cổng làng: the village gate on the track, ridge along the street's cross axis.
static func _gate() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var wall := Color("f1e3bf")
	for z: float in [-1.35, 1.35]:
		m.box(t, Vector3(0, 0.75, z), Vector3(0.36, 1.5, 0.36), wall)
		m.box(t, Vector3(0, 1.55, z), Vector3(0.46, 0.1, 0.46), Color("8d8676"))
		m.box(t, Vector3(0, 0.05, z), Vector3(0.44, 0.1, 0.44), Color("8d8676"))
	m.box(t, Vector3(0, 1.38, 0), Vector3(0.3, 0.42, 2.4), wall)
	m.box(t, Vector3(0.155, 1.38, 0), Vector3(0.02, 0.24, 1.0), Color("c8553d"))
	m.box(t, Vector3(-0.155, 1.38, 0), Vector3(0.02, 0.24, 1.0), Color("c8553d"))
	m.box(t, Vector3(0.166, 1.38, 0), Vector3(0.01, 0.06, 0.7), Color("e8b04a"))
	m.gable(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), Vector3(0, 1.6, 0), Vector3(3.4, 0.34, 0.8), Color("b8483a"), Color("b8483a"))
	m.box(t, Vector3(0, 1.96, 0), Vector3(0.12, 0.06, 3.3), Color("8f3a2e"))
	return m.commit()
