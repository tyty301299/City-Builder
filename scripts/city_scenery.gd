class_name CityScenery
extends Node3D
## Decorative world around and under the city: terrain, river, patchwork farmland,
## paddocks with sheep and cattle, farms, forested hills, a country town with a church
## and wind turbines on the ridge, the highway and the starter props at the entrance.
## Purely visual: it never reads or writes DataMap and never blocks placement. Built
## once per process from a fixed seed and shared by every game instance (MultiMesh
## where repeated). Windows and lamps glow with the shared `city_night` global.

const SEED: int = 20261219
const MASK_SIZE: int = 512
const MASK_EXTENT: float = 96.0
const RIVER_CENTER: float = 25.0
const WORLD_EXTENT: float = 260.0
const LAND_RING: float = 16.0
const CHUNK: float = 96.0
## Highway: [x, z, half width]. Arrives from the west through the town's main street
## and lines up with the entrance road (-1..1, 0); the east road crosses the river on
## the road bridge. On the land itself only the unowned meadow shows them.
const HIGHWAY_WEST: Array = [
	[-1.45, 0.0, 0.62], [-20.0, 0.0, 0.64], [-50.0, 0.0, 0.66], [-58.0, 1.2, 0.68], [-70.0, 4.5, 0.7], [-84.0, 9.0, 0.7], [-97.0, 13.0, 0.7]]
const HIGHWAY_EAST: Array = [
	[1.45, 0.0, 0.62], [20.0, 0.0, 0.64], [37.0, 0.0, 0.66], [50.0, -2.5, 0.68], [64.0, -7.5, 0.7], [80.0, -12.0, 0.7], [97.0, -15.0, 0.7]]
## Gravel lanes to the farms: [x, z, half width].
const LANES: Array = [
	[[-27.0, -1.4, 0.34], [-27.0, -12.0, 0.36], [-29.0, -22.0, 0.36], [-31.0, -27.5, 0.36]],
	[[-33.0, 1.4, 0.34], [-33.0, 14.0, 0.36], [-30.0, 26.0, 0.36], [-29.0, 31.5, 0.36]],
	[[-20.5, -1.2, 0.34], [-20.5, -24.0, 0.36], [-14.0, -38.0, 0.36], [4.0, -41.0, 0.36]],
	[[46.0, -1.2, 0.34], [47.0, 10.0, 0.36], [48.0, 18.0, 0.36]],
	[[54.0, -4.2, 0.34], [53.0, -20.0, 0.36], [52.0, -31.0, 0.36]],
]
const TOWN := Rect2(-52.0, -11.0, 30.0, 22.0)
const CHURCH := Vector2(-44.5, -3.4)
## Farmsteads: house, barn, silos, a machinery shed and a windpump around a yard.
const FARMS: Array[Vector2] = [Vector2(-31.0, -30.5), Vector2(-28.0, 34.5), Vector2(7.0, -42.5), Vector2(48.5, 21.5), Vector2(52.0, -34.5)]
## Fenced paddocks next to the land, each with a flock or a herd.
const PADDOCKS: Array = [
	{"rect": Rect2(-15.0, -32.0, 15.0, 10.0), "stock": "sheep"},
	{"rect": Rect2(3.0, -31.0, 13.0, 9.0), "stock": "cattle"},
	{"rect": Rect2(-12.0, 21.0, 15.0, 10.0), "stock": "cattle"},
	{"rect": Rect2(6.0, 22.0, 13.0, 9.0), "stock": "sheep"},
	{"rect": Rect2(33.5, 6.0, 9.0, 11.0), "stock": "sheep"},
]
## Patchwork crop fields (paddocks, farmyards, town and roads are cut out of them).
const FIELD_AREAS: Array[Rect2] = [Rect2(-60, -66, 82, 47), Rect2(-58, 19, 80, 47), Rect2(32.5, -66, 52, 132), Rect2(-88, -46, 32, 92)]
## Wind turbines along the far ridge: each settles on the highest ground near its spot.
const TURBINE_SPOTS: Array[Vector2] = [Vector2(-62, -14), Vector2(-64, -26), Vector2(-56, -36), Vector2(-46, -46), Vector2(-36, -56)]
const BRIDGE_Z: float = 0.0
## Starter props live on cells near the entrance and hide when a cell is used or
## sinks under a lake; on sculpted land they stand on the ground where they are.
const STARTERS: Array = [
	{"kind": "gum", "at": Vector2(2.5, -2.5), "cells": [Vector2i(2, -3), Vector2i(3, -3), Vector2i(2, -2), Vector2i(3, -2)], "reach": 0.9},
	{"kind": "bus_stop", "at": Vector2(2.0, -1.0), "cells": [Vector2i(2, -1)]},
	{"kind": "welcome_sign", "at": Vector2(-2.0, 0.8), "cells": [Vector2i(-2, 1)], "yaw": 0.8},
	{"kind": "letterbox", "at": Vector2(-3.0, 2.0), "cells": [Vector2i(-3, 2)], "yaw": 0.6},
	{"kind": "wattle", "at": Vector2(-3.0, -3.0), "cells": [Vector2i(-3, -3)]},
	{"kind": "flowers", "at": Vector2(-1.0, -2.0), "cells": [Vector2i(-1, -2)]},
	{"kind": "flowers", "at": Vector2(-1.0, 2.0), "cells": [Vector2i(-1, 2)]},
	{"kind": "bales", "at": Vector2(2.0, 2.0), "cells": [Vector2i(2, 2)], "yaw": 0.4},
]
## Weatherboard paint: cream, heritage green, duck-egg blue, white, butter, soft grey,
## federation red, sage, pale pink.
const WALLS: Array[String] = ["f1e6c8", "b9cfae", "b7d3dc", "f6f4ee", "f2dc9a", "d3d6d8", "c98a74", "cfd9b8", "eecdc4"]
const ROOFS: Array[String] = ["b2483a", "5e7d6e", "8d969e", "3f5a6e"]
## Welcome sign text (player-facing, Vietnamese like the HUD).
const WELCOME_TEXT: String = "Chào mừng"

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
## Rain haze (CityDaylight, 0..1): the fog closes in a little.
var haze: float = 0.0:
	set(value):
		if absf(value - haze) > 0.005:
			haze = value
			if _zoom > 0.0:
				_apply_zoom(_zoom)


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
		node.material_override = world[str(batch.material) + "_material"] if batch.material != "plain" else world.material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if batch.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	for single: Dictionary in world.singles:
		var node := MeshInstance3D.new()
		node.name = str(single.name)
		node.mesh = single.mesh
		node.transform = single.transform
		node.material_override = world.single_material
		add_child(node)
	for starter: Dictionary in STARTERS:
		var node := MeshInstance3D.new()
		node.name = "Starter_" + str(starter.kind)
		node.mesh = world.starter_meshes[starter.kind]
		node.position = Vector3(starter.at.x, -0.02, starter.at.y)
		node.rotation.y = float(starter.get("yaw", 0.0))
		node.material_override = world.single_material
		add_child(node)
		if starter.kind == "welcome_sign":
			node.add_child(_welcome_label())
		_starters.append({"node": node, "cells": starter.cells, "at": starter.at, "reach": float(starter.get("reach", 0.3))})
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


## The board's lettering, both faces; hides with the sign.
func _welcome_label() -> Label3D:
	var label := Label3D.new()
	label.name = "Text"
	label.text = WELCOME_TEXT
	label.font = preload("res://fonts/lilita_one_regular.ttf")
	label.font_size = 40
	label.pixel_size = 0.0034
	label.modulate = Color("2f5d43")
	label.outline_size = 0
	label.position = Vector3(0.0, 0.44, 0.026)
	label.shaded = true
	label.double_sided = true
	return label


## The Ground plane is the edit-mode grid and the land is the sculpted terrain: both
## share the painted roads and lanes, which show on the land's unowned meadow only.
func _attach_ground() -> void:
	# The Builder makes its terrain in its own _ready, which may run after ours.
	if _builder != null and _land == null:
		_land = _builder.get("terrain") as CityTerrain
		if _land != null:
			_land.changed.connect(_on_terrain_changed)
	var materials: Array[ShaderMaterial] = []
	if _land != null:
		materials.append(_land.land_material)
	var ground := get_node_or_null("../Ground") as MeshInstance3D
	if ground != null:
		for material: Material in [ground.material_override, (ground.mesh as PlaneMesh).material if ground.mesh is PlaneMesh else null]:
			if material is ShaderMaterial:
				materials.append(material as ShaderMaterial)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("world_mask", _world().mask)
		material.set_shader_parameter("mask_extent", MASK_EXTENT)
		material.set_shader_parameter("river_center", RIVER_CENTER)
	_owned_half = -1.0
	_recolor_kit_greens()
	refresh_starters()


## Materials whose ground can look wet in the rain (CityDaylight sets `wetness`).
func ground_materials() -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = [_terrain_material]
	if _land != null:
		result.append(_land.land_material)
	var ground := get_node_or_null("../Ground") as MeshInstance3D
	if ground != null and ground.material_override is ShaderMaterial:
		result.append(ground.material_override as ShaderMaterial)
	return result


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
		(world.spin_material as ShaderMaterial).set_shader_parameter("spin", 0.0 if reduced else 1.1)
		(world.water_material as ShaderMaterial).set_shader_parameter("flow", 0.0 if reduced else 1.0)
		if _land != null:
			# Lakes ripple like the river and rest with it.
			_land.lake_material.set_shader_parameter("flow", 0.0 if reduced else 1.0)


## Fog and shadow range follow the camera distance so the city stays crisp at every
## zoom while the countryside melts into the horizon haze.
func _apply_zoom(zoom: float) -> void:
	if _environment != null:
		_environment.fog_depth_begin = (zoom * 1.15 + 10.0) * (1.0 - 0.45 * haze)
		_environment.fog_depth_end = (zoom * 1.6 + 80.0) * (1.0 - 0.35 * haze)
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
		if _land != null:
			_land.land_material.set_shader_parameter("owned_half", owned)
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
	var spin_material := material.duplicate() as ShaderMaterial
	spin_material.set_shader_parameter("spin", 1.1)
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
		"material": material, "sway_material": sway_material, "spin_material": spin_material,
		"single_material": single_material, "water_material": water_material, "kit_grass": kit_grass,
		"batches": [], "singles": [], "counts": {},
		"starter_meshes": {
			"gum": _big_gum(), "bus_stop": _bus_stop(), "welcome_sign": _welcome_sign(), "letterbox": _letterbox(),
			"wattle": _wattle(), "flowers": _flower_bed(), "bales": _bales(true),
		},
	}
	_populate(noise, detail)
	return _cache


static func _track_points(track: Array) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for entry: Array in track:
		points.append(Vector3(entry[0], entry[1], entry[2]))
	return points


## Distance to the highway's centre line (both roads).
static func _distance_to_road(point: Vector2) -> float:
	if _segments.is_empty():
		for track: Array in [HIGHWAY_WEST, HIGHWAY_EAST]:
			for i: int in range(track.size() - 1):
				_segments.append(Vector2(track[i][0], track[i][1]))
				_segments.append(Vector2(track[i + 1][0], track[i + 1][1]))
	return _distance_to(_segments, point)


static func _distance_to(segments: PackedVector2Array, point: Vector2) -> float:
	var best: float = INF
	for i: int in range(0, segments.size(), 2):
		var a: Vector2 = segments[i]
		var ab: Vector2 = segments[i + 1] - a
		var t: float = clampf((point - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, point.distance_squared_to(a + ab * t))
	return sqrt(best)


static func _lane_segments() -> PackedVector2Array:
	var result := PackedVector2Array()
	for lane: Array in LANES:
		for i: int in range(lane.size() - 1):
			result.append(Vector2(lane[i][0], lane[i][1]))
			result.append(Vector2(lane[i + 1][0], lane[i + 1][1]))
	return result


static func _paint_mask() -> ImageTexture:
	return ImageTexture.create_from_image(mask_image())


## The painted world mask (see sprites/ground.gdshader for its channels).
static func mask_image() -> Image:
	var image := Image.create(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for index: int in range(FIELD_AREAS.size()):
		# G turns the field layout by 90 degrees so neighbouring areas differ.
		image.fill_rect(_mask_rect(FIELD_AREAS[index]), Color(0, float(index % 2), 1, 0))
	# Paddocks, the town and the farmyards are grass or gravel, not crops.
	for paddock: Dictionary in PADDOCKS:
		image.fill_rect(_mask_rect((paddock.rect as Rect2).grow(0.6)), Color(0, 0, 0, 0))
	image.fill_rect(_mask_rect(TOWN.grow(2.0)), Color(0, 0, 0, 0))
	for farm: Vector2 in FARMS:
		image.fill_rect(_mask_rect(Rect2(farm - Vector2(6.5, 4.5), Vector2(13.0, 9.0))), Color(0, 0, 0, 0))
		image.fill_rect(_mask_rect(Rect2(farm - Vector2(3.6, 2.4), Vector2(7.2, 4.8))), Color(0, 0, 0, 1))
	# Town footpaths both sides of the main street and the church yard.
	image.fill_rect(_mask_rect(Rect2(TOWN.position.x + 1.0, -1.75, TOWN.size.x - 2.0, 3.5)), Color(0, 0, 0, 1))
	image.fill_rect(_mask_rect(Rect2(CHURCH - Vector2(1.6, 1.4), Vector2(3.2, 2.0))), Color(0, 0, 0, 1))
	for lane: Array in LANES:
		var points: Array[Vector3] = _track_points(lane)
		for i: int in range(points.size() - 1):
			_paint_segment(image, points[i], points[i + 1], false)
	for track: Array in [HIGHWAY_WEST, HIGHWAY_EAST]:
		var points: Array[Vector3] = _track_points(track)
		for i: int in range(points.size() - 1):
			_paint_segment(image, points[i], points[i + 1], true)
	return image


static func _mask_rect(rect: Rect2) -> Rect2i:
	var scale: float = MASK_SIZE / (MASK_EXTENT * 2.0)
	var start := Vector2i(int((rect.position.x + MASK_EXTENT) * scale), int((rect.position.y + MASK_EXTENT) * scale))
	var finish := Vector2i(int((rect.end.x + MASK_EXTENT) * scale), int((rect.end.y + MASK_EXTENT) * scale))
	start = start.clamp(Vector2i.ONE, Vector2i.ONE * (MASK_SIZE - 2))
	finish = finish.clamp(Vector2i.ONE, Vector2i.ONE * (MASK_SIZE - 2))
	return Rect2i(start, finish - start)


## Paints one stretch of road (R coverage, G signed offset from the centre line, B
## cleared) or of gravel lane (A coverage). Coverage is 0.5 at the edge and rises
## linearly inward over a soft 0.35 m, so the shader can place an edge line in it.
static func _paint_segment(image: Image, a: Vector3, b: Vector3, road: bool) -> void:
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
	var along: Vector2 = (to - from).normalized()
	var length_squared: float = maxf(from.distance_squared_to(to), 0.0001)
	for py: int in range(y0, y1):
		for px: int in range(x0, x1):
			var point := Vector2((px + 0.5) * texel - MASK_EXTENT, (py + 0.5) * texel - MASK_EXTENT)
			var t: float = clampf((point - from).dot(to - from) / length_squared, 0.0, 1.0)
			var closest: Vector2 = from.lerp(to, t)
			var distance: float = point.distance_to(closest)
			var value: float = clampf((lerpf(a.z, b.z, t) - distance) / 0.7 + 0.5, 0.0, 1.0)
			if value <= 0.0:
				continue
			var color: Color = image.get_pixel(px, py)
			if road:
				if value > color.r:
					var side: float = signf(along.cross(point - closest))
					color.r = value
					color.g = clampf(0.5 + side * distance * 0.5, 0.0, 1.0)
					color.b = 0.0
					color.a = 0.0
					image.set_pixel(px, py, color)
			elif value > color.a:
				color.a = value
				color.b = minf(color.b, 1.0 - value)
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
		rise *= smoothstep(2.0, 12.0, _distance_to_road(Vector2(x, z)))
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

## Kinds that sway in the wind, turn like a rotor, or cast shadows near the land.
const SWAY_KINDS: Array[String] = ["oak", "gum", "pine", "willow", "shrub", "hedge"]
const SPIN_KINDS: Array[String] = ["rotor", "fan"]
const SHADOW_KINDS: Array[String] = ["oak", "gum", "pine", "willow", "cottage", "cottage_b", "brick", "shop", "barn", "silo", "shed", "turbine", "windpump", "bales"]


static func _populate(noise: FastNoiseLite, detail: FastNoiseLite) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var meshes: Dictionary = {
		"oak": _oak(), "gum": _gum(), "pine": _pine(), "far": _far_tree(), "willow": _willow(), "shrub": _shrub(),
		"hedge": _hedge(), "fence": _fence(), "pole": _pole(), "sheep": _sheep(), "cow": _cow(), "bales": _bales(false),
		"cottage": _cottage(Color(ROOFS[0])), "cottage_b": _cottage(Color(ROOFS[2])), "brick": _brick_house(), "shop": _shop(),
		"barn": _barn(), "silo": _silos(), "shed": _shed(), "windpump": _windpump(), "fan": _windpump_fan(),
		"turbine": _turbine(), "rotor": _rotor(), "tractor": _tractor(), "duck": _duck(), "boat": _boat(),
	}
	var groups: Dictionary = {}
	var ground := func(x: float, z: float) -> float:
		return height_at(x, z, noise, detail)
	var add := func(kind: String, position: Vector3, yaw: float, scale: Vector3, tint: Color) -> void:
		if not groups.has(kind):
			groups[kind] = []
		(groups[kind] as Array).append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scale), position), tint.srgb_to_linear()])
	var lanes: PackedVector2Array = _lane_segments()
	var blocked := func(point: Vector2, clearance: float) -> bool:
		var ring: float = maxf(absf(point.x + 0.5), absf(point.y + 0.5))
		if ring < 17.0 + clearance:
			return true
		if absf(point.x - river_x(point.y)) < 3.6 + clearance:
			return true
		if _distance_to_road(point) < 1.0 + clearance:
			return true
		if _distance_to(lanes, point) < 0.5 + clearance:
			return true
		return false
	var in_fields := func(point: Vector2) -> bool:
		var inside: bool = false
		for rect: Rect2 in FIELD_AREAS:
			inside = inside or rect.has_point(point)
		for paddock: Dictionary in PADDOCKS:
			if (paddock.rect as Rect2).grow(1.0).has_point(point):
				return false
		for farm: Vector2 in FARMS:
			if Rect2(farm - Vector2(6.5, 4.5), Vector2(13.0, 9.0)).has_point(point):
				return false
		return inside and not TOWN.grow(2.0).has_point(point)
	var near_farm := func(point: Vector2, margin: float) -> bool:
		for farm: Vector2 in FARMS:
			if Rect2(farm - Vector2(6.5, 4.5), Vector2(13.0, 9.0)).grow(margin).has_point(point):
				return true
		return false
	var leaves: Array[Color] = [Color("ffffff"), Color("e8f2d6"), Color("f6ffe6"), Color("dbe9d2"), Color("fff4dc")]
	var tree_kind := func(roll: float) -> String:
		return "oak" if roll < 0.45 else ("gum" if roll < 0.8 else "pine")

	# The town: weatherboard cottages, brick houses and a row of verandah shops along
	# the main street, the church set back on the north side, gardens behind.
	var lane_gaps: Array[float] = [-27.0, -33.0, -20.5]
	for side: int in [-1, 1]:
		var x: float = TOWN.end.x - 1.4
		while x > TOWN.position.x + 1.0:
			var gap: bool = false
			for lane_x: float in lane_gaps:
				gap = gap or absf(x - lane_x) < 1.3
			if gap or (side < 0 and absf(x - CHURCH.x) < 2.6):
				x -= 0.6
				continue
			var shops: bool = x < -31.0 and x > -42.0
			var kind: String = "shop" if shops else ["cottage", "cottage_b", "brick", "cottage"][rng.randi() % 4]
			var width: float = 1.0 if shops else (1.2 if kind == "brick" else 1.3)
			var center: float = x - width * 0.5
			var front: float = float(side) * (1.85 if shops else rng.randf_range(2.5, 3.1))
			var yaw: float = 0.0 if side < 0 else PI
			var wall := Color(WALLS[rng.randi_range(0, WALLS.size() - 1)])
			add.call(kind, Vector3(center, ground.call(center, front) - 0.02, front), yaw, Vector3.ONE, wall)
			if not shops and rng.randf() < 0.55:
				var garden := Vector2(center + rng.randf_range(-0.5, 0.5), front + float(side) * rng.randf_range(1.6, 2.4))
				add.call(["oak", "gum", "shrub"][rng.randi() % 3], Vector3(garden.x, ground.call(garden.x, garden.y), garden.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.6, 0.85), leaves[rng.randi() % leaves.size()])
			x -= width + (0.05 if shops else rng.randf_range(0.5, 1.1))
	# A second row of homes behind the main street, facing it, with trees between.
	for i: int in range(18):
		var point := Vector2(rng.randf_range(TOWN.position.x + 1.5, TOWN.end.x - 1.0), rng.randf_range(5.6, 9.5) * (1.0 if i % 2 == 0 else -1.0))
		if blocked.call(point, 0.8) or Vector2(point.x - CHURCH.x, point.y - CHURCH.y).length() < 3.4:
			continue
		var facing: float = 0.0 if point.y < 0.0 else PI
		add.call(["cottage", "cottage_b", "brick"][i % 3], Vector3(point.x, ground.call(point.x, point.y) - 0.02, point.y), facing + rng.randf_range(-0.08, 0.08), Vector3.ONE, Color(WALLS[rng.randi_range(0, WALLS.size() - 1)]))
	for i: int in range(34):
		var point := Vector2(rng.randf_range(TOWN.position.x, TOWN.end.x), rng.randf_range(TOWN.position.y, TOWN.end.y))
		if absf(point.y) < 4.0 or blocked.call(point, 0.3):
			continue
		add.call(tree_kind.call(rng.randf()), Vector3(point.x, ground.call(point.x, point.y), point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.75, 1.05), leaves[rng.randi() % leaves.size()])

	# Farmsteads around a gravel yard.
	var barn_reds: Array[Color] = [Color("b5473a"), Color("a63f35"), Color("f1ede4"), Color("b5473a"), Color("c45a3f")]
	for index: int in range(FARMS.size()):
		var farm: Vector2 = FARMS[index]
		var turn: float = float(index % 4) * PI * 0.5
		var frame := Transform3D(Basis(Vector3.UP, turn), Vector3(farm.x, 0.0, farm.y))
		var place := func(kind: String, local: Vector2, yaw: float, tint: Color, scale: float = 1.0) -> void:
			var at: Vector3 = frame * Vector3(local.x, 0.0, local.y)
			add.call(kind, Vector3(at.x, ground.call(at.x, at.z) - 0.02, at.z), turn + yaw, Vector3.ONE * scale, tint)
		place.call("cottage", Vector2(-2.4, -0.4), PI * 0.5, Color(WALLS[[3, 0, 3, 2, 3][index]]))
		place.call("barn", Vector2(2.2, 0.6), 0.0, barn_reds[index])
		place.call("silo", Vector2(2.4, -2.2), 0.0, Color.WHITE)
		place.call("shed", Vector2(-0.2, 2.7), PI, Color(["b9c4b0", "c9c2b0", "aebfc4", "c2c8c0", "b9c4b0"][index]))
		place.call("windpump", Vector2(-4.6, 2.6), 0.3, Color.WHITE)
		var hub: Vector3 = frame * Vector3(-4.6, 0.0, 2.6)
		add.call("fan", Vector3(hub.x, ground.call(hub.x, hub.z) - 0.02 + 1.68, hub.z) + Basis(Vector3.UP, turn + 0.3) * Vector3(0.0, 0.0, 0.13), turn + 0.3, Vector3.ONE, Color.WHITE)
		for k: int in range(5):
			var spot := Vector2(rng.randf_range(-5.8, 5.8), rng.randf_range(-4.2, 4.2) * (1.0 if k % 2 == 0 else -1.0))
			if absf(spot.x) < 4.0 and absf(spot.y) < 3.4:
				spot.y = 3.9 * signf(spot.y if spot.y != 0.0 else 1.0)
			place.call(["oak", "gum", "oak", "pine", "gum"][k], spot, rng.randf() * TAU, leaves[rng.randi() % leaves.size()], rng.randf_range(0.8, 1.05))
		place.call("bales", Vector2(4.6, -3.0), 0.5, Color.WHITE)
		if index % 2 == 0:
			place.call("tractor", Vector2(0.8, -1.8), 0.9, Color.WHITE)

	# Paddocks: post-and-rail fence with a gate gap, a flock or a herd inside, a shade tree.
	var coats: Array[Color] = [Color("7a4a2c"), Color("2e2b29"), Color("b57a46"), Color("e9e2d4"), Color("5c3a24")]
	for paddock: Dictionary in PADDOCKS:
		var rect: Rect2 = paddock.rect
		var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		for edge: int in range(4):
			var from: Vector2 = corners[edge]
			var to: Vector2 = corners[(edge + 1) % 4]
			var length: float = from.distance_to(to)
			var yaw: float = atan2(-(to.y - from.y), to.x - from.x)
			var count: int = int(floor(length / 2.0))
			for k: int in range(count):
				if edge == 0 and k == count / 2:
					continue
				var at: Vector2 = from.lerp(to, float(k) / float(count))
				add.call("fence", Vector3(at.x, ground.call(at.x, at.y) - 0.01, at.y), yaw, Vector3(length / (float(count) * 2.0), 1.0, 1.0), Color.WHITE)
		var sheep: bool = paddock.stock == "sheep"
		var herd: int = rng.randi_range(14, 20) if sheep else rng.randi_range(7, 10)
		var clump := Vector2(rng.randf_range(0.3, 0.7), rng.randf_range(0.3, 0.7))
		for k: int in range(herd):
			var spot := rect.position + rect.size * Vector2(clampf(clump.x + rng.randfn(0.0, 0.2), 0.08, 0.92), clampf(clump.y + rng.randfn(0.0, 0.2), 0.08, 0.92))
			add.call("sheep" if sheep else "cow", Vector3(spot.x, ground.call(spot.x, spot.y) - 0.01, spot.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.2, 1.4), Color(["fbf8f0", "efe8d8", "f6f1e4"][k % 3]) if sheep else coats[rng.randi() % coats.size()])
		var shade := rect.position + rect.size * Vector2(0.82, 0.25)
		add.call("oak", Vector3(shade.x, ground.call(shade.x, shade.y), shade.y), rng.randf() * TAU, Vector3.ONE * 1.15, leaves[0])

	# Hedgerows and timber power poles along the highway beyond the town.
	for track: Array in [HIGHWAY_WEST, HIGHWAY_EAST]:
		var points: Array[Vector3] = _track_points(track)
		for i: int in range(points.size() - 1):
			var a := Vector2(points[i].x, points[i].y)
			var b := Vector2(points[i + 1].x, points[i + 1].y)
			var direction: Vector2 = (b - a).normalized()
			var normal := Vector2(-direction.y, direction.x)
			var yaw: float = atan2(-direction.y, direction.x)
			var length: float = a.distance_to(b)
			var t: float = 1.0
			while t < length:
				var at: Vector2 = a + direction * t
				for side: float in [-1.0, 1.0]:
					var spot: Vector2 = at + normal * side * 1.75
					if rng.randf() < 0.62 and not blocked.call(spot, -0.6) and not TOWN.grow(3.0).has_point(spot) and _distance_to(lanes, spot) > 1.6:
						add.call("hedge", Vector3(spot.x, ground.call(spot.x, spot.y), spot.y), yaw + rng.randf_range(-0.05, 0.05), Vector3(1.0, rng.randf_range(0.85, 1.15), 1.0), leaves[rng.randi() % leaves.size()])
				var pole: Vector2 = at - normal * 2.4
				if int(t) % 7 == 0 and maxf(absf(pole.x), absf(pole.y)) > 18.5 and absf(pole.x - river_x(pole.y)) > 4.5 and not TOWN.has_point(pole):
					add.call("pole", Vector3(pole.x, ground.call(pole.x, pole.y), pole.y), yaw, Vector3.ONE, Color.WHITE)
				t += 2.1

	# Riverside willows and gums, with gaps.
	var z: float = -120.0
	while z < 120.0:
		for bank: int in [-1, 1]:
			if rng.randf() < 0.4:
				var point := Vector2(river_x(z) + float(bank) * rng.randf_range(4.4, 6.2), z + rng.randf_range(-1.0, 1.0))
				if maxf(absf(point.x + 0.5), absf(point.y + 0.5)) > 17.8 and absf(point.y - BRIDGE_Z) > 3.0 and _distance_to_road(point) > 1.6:
					var kind: String = "willow" if rng.randf() < 0.55 else "gum"
					add.call(kind, Vector3(point.x, ground.call(point.x, point.y), point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.9, 1.2), leaves[rng.randi() % leaves.size()])
		z += rng.randf_range(2.4, 4.2)

	# Copses between the fields and around the land, framing the city.
	var groves: Array[Vector2] = [Vector2(-22, -17), Vector2(-24, 20), Vector2(19.5, -20), Vector2(19, 19), Vector2(-8, -45),
		Vector2(14, -52), Vector2(-6, 37), Vector2(40, -22), Vector2(44, 32), Vector2(-62, -8), Vector2(-60, 22), Vector2(22, -40),
		Vector2(-44, -48), Vector2(-46, 44), Vector2(10, 48), Vector2(62, 2), Vector2(36, 52), Vector2(-40, -20), Vector2(-15, 52)]
	for grove: Vector2 in groves:
		var count: int = rng.randi_range(6, 12)
		for i: int in range(count):
			var point: Vector2 = grove + Vector2(rng.randfn(0.0, 2.2), rng.randfn(0.0, 2.2))
			if blocked.call(point, 0.4) or TOWN.has_point(point) or near_farm.call(point, 0.5):
				continue
			var roll: float = rng.randf()
			var kind: String = "shrub" if roll > 0.9 else tree_kind.call(roll / 0.9)
			add.call(kind, Vector3(point.x, ground.call(point.x, point.y), point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.85, 1.25), leaves[rng.randi() % leaves.size()])
	# Lone hedgerow oaks out in the fields, as in the English and Australian farmland.
	for i: int in range(70):
		var point := Vector2(rng.randf_range(-86.0, 84.0), rng.randf_range(-66.0, 66.0))
		if not in_fields.call(point) or blocked.call(point, 0.6):
			continue
		add.call("oak" if rng.randf() < 0.7 else "gum", Vector3(point.x, ground.call(point.x, point.y), point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.0, 1.3), leaves[rng.randi() % leaves.size()])
	# Round hay bales left in a few fields.
	for i: int in range(26):
		var point := Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(-62.0, 62.0))
		if not in_fields.call(point) or blocked.call(point, 0.6):
			continue
		add.call("bales", Vector3(point.x, ground.call(point.x, point.y) - 0.02, point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.85, 1.05), Color.WHITE)
	# A loose line of shrubs and trees along the land border, not a wall.
	for i: int in range(80):
		var t: float = rng.randf()
		var edge: int = rng.randi_range(0, 3)
		var along: float = lerpf(-19.5, 18.5, t)
		var out: float = rng.randf_range(17.8, 21.0)
		var point: Vector2 = [Vector2(along, -out - 1.0), Vector2(along, out), Vector2(-out - 1.0, along), Vector2(out, along)][edge]
		if blocked.call(point, 0.2):
			continue
		var paddocked: bool = false
		for paddock: Dictionary in PADDOCKS:
			paddocked = paddocked or (paddock.rect as Rect2).grow(0.8).has_point(point)
		if paddocked:
			continue
		var kind: String = "shrub" if rng.randf() < 0.42 else tree_kind.call(rng.randf() * 0.85)
		add.call(kind, Vector3(point.x, ground.call(point.x, point.y), point.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.8, 1.15), leaves[rng.randi() % leaves.size()])

	# Forests on the hills: gums and oaks low down, pines up high; simpler with distance.
	var gx: float = -140.0
	while gx < 140.0:
		var gz: float = -140.0
		while gz < 140.0:
			var point := Vector2(gx + rng.randf_range(-1.4, 1.4), gz + rng.randf_range(-1.4, 1.4))
			var height: float = ground.call(point.x, point.y)
			var forest: float = detail.get_noise_2d(point.x * 1.7 + 50.0, point.y * 1.7)
			if height > 1.2 and forest > -0.15 and point.length() < 138.0 and not blocked.call(point, 1.0) and not near_farm.call(point, 1.0):
				var radius: float = point.length()
				var kind: String = "far"
				if radius < 72.0:
					kind = "pine" if height > 4.2 or forest > 0.25 else ("gum" if forest > 0.02 else "oak")
				var scale: float = rng.randf_range(1.1, 1.6) * (1.0 + clampf((radius - 60.0) / 50.0, 0.0, 1.4))
				add.call(kind, Vector3(point.x, height - 0.1, point.y), rng.randf() * TAU, Vector3.ONE * scale, Color(0.74, 0.82, 0.76) * rng.randf_range(0.84, 1.0))
			gz += 2.8 if point.length() < 80.0 else 6.0
		gx += 2.8 if absf(gx) < 80.0 else 6.0

	# Wind turbines on the ridge, each on the highest ground near its spot.
	for spot: Vector2 in TURBINE_SPOTS:
		var best: Vector2 = spot
		for dx: int in range(-2, 3):
			for dz: int in range(-2, 3):
				var probe: Vector2 = spot + Vector2(dx, dz) * 2.0
				if ground.call(probe.x, probe.y) > ground.call(best.x, best.y):
					best = probe
		var base: float = ground.call(best.x, best.y) - 0.05
		var facing: float = 0.75
		var size: float = 1.5
		add.call("turbine", Vector3(best.x, base, best.y), facing, Vector3.ONE * size, Color.WHITE)
		add.call("rotor", Vector3(best.x, base + 5.05 * size, best.y) + Basis(Vector3.UP, facing) * Vector3(0.0, 0.0, 0.3 * size), facing, Vector3.ONE * size, Color.WHITE)

	# Ducks paddling and two rowboats moored on the river.
	for i: int in range(12):
		var along: float = 9.0 + rng.randfn(0.0, 1.6)
		add.call("duck", Vector3(river_x(along) + rng.randfn(0.0, 0.8), -0.24, along), rng.randf_range(-0.6, 0.6) + PI * 0.5, Vector3.ONE, Color.WHITE)
	for z_boat: float in [11.0, -21.0]:
		var bank: float = 2.2 if z_boat > 0.0 else -2.2
		add.call("boat", Vector3(river_x(z_boat) + bank, -0.24, z_boat), atan2(river_x(z_boat + 1.0) - river_x(z_boat), 1.0), Vector3.ONE, Color("ffffff") if z_boat > 0.0 else Color("cfe3ef"))

	var counts: Dictionary = _cache.counts
	for kind: String in groups:
		counts[kind] = (groups[kind] as Array).size()
		var material: String = "sway" if kind in SWAY_KINDS else ("spin" if kind in SPIN_KINDS else "plain")
		_batch(meshes[kind], groups[kind], SHADOW_KINDS.has(kind), material)
	var singles: Array = _cache.singles
	singles.append({"name": "Bridge", "mesh": _road_bridge(), "transform": Transform3D(Basis.IDENTITY, Vector3(river_x(BRIDGE_Z), 0.0, BRIDGE_Z))})
	var church_y: float = height_at(CHURCH.x, CHURCH.y, noise, detail) - 0.02
	singles.append({"name": "Church", "mesh": _church(), "transform": Transform3D(Basis.IDENTITY, Vector3(CHURCH.x, church_y, CHURCH.y + 1.2))})


## Band of the world a position falls in: the middle 96 m around the land, or one of the
## eight surrounding regions. Each band of a large set is its own MultiMesh, so the
## camera frustum can cull it, and only the middle band casts shadows.
static func _band(value: float) -> int:
	return 0 if absf(value) < CHUNK * 0.5 else int(signf(value))


static func _batch(mesh: ArrayMesh, entries: Array, shadow: bool, material: String) -> void:
	var chunks: Dictionary = {}
	# Small sets are not worth splitting: the middle band and one batch for the rest.
	var split: bool = entries.size() >= 120
	for entry: Array in entries:
		var origin: Vector3 = (entry[0] as Transform3D).origin
		var key := Vector2i(_band(origin.x), _band(origin.z))
		if not split and key != Vector2i.ZERO:
			key = Vector2i(2, 2)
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
		(_cache.batches as Array).append({"multimesh": multimesh, "origins": origins, "shadow": shadow and near, "material": material})


# --- Low-poly models ---------------------------------------------------------------
# Tint codes (UV2.y, see sprites/scenery.gdshader): 0 keep, 1 instance tint,
# 2 window that lights at night, 3 lamp that is always lit at night.

const GLASS := Color("3e4c5a")
const TRIM := Color("f4f1ea")
const TIMBER := Color("8a6a4c")


static func _oak() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.cylinder(t, Vector3.ZERO, 0.08, 0.055, 0.6, 5, Color("6b4f36"))
	m.blob(t, Vector3(0, 0.98, 0), Vector3(0.56, 0.44, 0.54), Color("4c7d33"), 1.0, false, 3)
	m.blob(t, Vector3(0.26, 1.18, 0.1), Vector3(0.36, 0.32, 0.36), Color("5a8c3b"), 1.0, false, 5)
	m.blob(t, Vector3(-0.24, 1.12, -0.16), Vector3(0.34, 0.3, 0.34), Color("467631"), 1.0, false, 7)
	return m.commit()


## Eucalyptus: pale trunk forking into limbs and a sparse, clumpy grey-green crown.
static func _gum() -> ArrayMesh:
	var m := SceneryMesh.new()
	var bark := Color("ddd6c8")
	var t := Transform3D(Basis(Vector3.FORWARD, 0.06), Vector3.ZERO)
	m.cylinder(t, Vector3.ZERO, 0.065, 0.045, 0.85, 5, bark)
	for i: int in range(3):
		var angle: float = TAU * float(i) / 3.0 + 0.4
		var limb := Transform3D(Basis(Vector3.UP, -angle) * Basis(Vector3.FORWARD, 0.5), t * Vector3(0, 0.78, 0))
		m.cylinder(limb, Vector3.ZERO, 0.035, 0.02, 0.5, 4, bark)
	var clumps: Array[Vector4] = [Vector4(0.25, 1.32, 0.05, 0.3), Vector4(-0.22, 1.42, 0.15, 0.28), Vector4(0.02, 1.25, -0.27, 0.27), Vector4(0.0, 1.6, 0.0, 0.25)]
	for i: int in range(clumps.size()):
		var c: Vector4 = clumps[i]
		m.blob(Transform3D.IDENTITY, Vector3(c.x, c.y, c.z), Vector3(c.w, c.w * 0.62, c.w), Color("6e9050") if i % 2 == 0 else Color("5f8447"), 1.0, false, 20 + i)
	return m.commit()


static func _pine() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.cylinder(t, Vector3.ZERO, 0.06, 0.05, 0.35, 5, Color("5e4330"))
	m.cylinder(t, Vector3(0, 0.25, 0), 0.44, 0.0, 0.72, 7, Color("2f5d3c"), 1.0)
	m.cylinder(t, Vector3(0, 0.62, 0), 0.35, 0.0, 0.62, 7, Color("356644"), 1.0)
	m.cylinder(t, Vector3(0, 0.98, 0), 0.25, 0.0, 0.52, 7, Color("3b6e49"), 1.0)
	return m.commit()


static func _far_tree() -> ArrayMesh:
	var m := SceneryMesh.new()
	m.blob(Transform3D.IDENTITY, Vector3(0, 0.7, 0), Vector3(0.55, 0.7, 0.55), Color("3f7034"), 1.0, false, 9)
	return m.commit()


static func _willow() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.cylinder(t, Vector3.ZERO, 0.08, 0.06, 0.55, 5, Color("6b5a44"))
	m.blob(t, Vector3(0, 0.62, 0), Vector3(0.66, 0.42, 0.66), Color("86ab52"), 1.0, false, 31, -0.7)
	m.blob(t, Vector3(0, 0.95, 0), Vector3(0.5, 0.36, 0.5), Color("97b960"), 1.0, false, 33)
	return m.commit()


static func _shrub() -> ArrayMesh:
	var m := SceneryMesh.new()
	m.blob(Transform3D.IDENTITY, Vector3(0, 0.18, 0), Vector3(0.32, 0.24, 0.3), Color("5f9c3c"), 1.0, false, 4, -0.5)
	m.blob(Transform3D.IDENTITY, Vector3(0.2, 0.14, 0.1), Vector3(0.2, 0.17, 0.2), Color("6fa848"), 1.0, false, 6, -0.5)
	return m.commit()


## Wattle: a soft green bush covered in golden puffs.
static func _wattle() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.blob(t, Vector3(0, 0.26, 0), Vector3(0.36, 0.3, 0.34), Color("6f8f4a"), 0.0, false, 8, -0.6)
	var puffs: Array[Vector3] = [Vector3(0.2, 0.38, 0.12), Vector3(-0.16, 0.42, 0.08), Vector3(0.04, 0.5, -0.12), Vector3(-0.1, 0.3, 0.24), Vector3(0.24, 0.26, -0.16)]
	for i: int in range(puffs.size()):
		m.blob(t, puffs[i], Vector3(0.11, 0.1, 0.11), Color("f2c53d") if i % 2 == 0 else Color("f7d45a"), 0.0, false, 60 + i)
	return m.commit()


static func _flower_bed() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.blob(t, Vector3(-0.18, 0.16, -0.12), Vector3(0.26, 0.2, 0.24), Color("5c9b3c"), 0.0, false, 1, -0.5)
	m.blob(t, Vector3(0.16, 0.2, 0.1), Vector3(0.24, 0.24, 0.22), Color("d8558a"), 0.0, false, 2, -0.5)
	m.blob(t, Vector3(0.2, 0.12, -0.24), Vector3(0.15, 0.12, 0.15), Color("f2c14e"), 0.0, false, 3, -0.5)
	m.blob(t, Vector3(-0.22, 0.12, 0.24), Vector3(0.16, 0.13, 0.16), Color("f6f0e6"), 0.0, false, 4, -0.5)
	return m.commit()


## A short hedgerow run along local X, about 2.1 m long.
static func _hedge() -> ArrayMesh:
	var m := SceneryMesh.new()
	m.blob(Transform3D.IDENTITY, Vector3(-0.5, 0.24, 0), Vector3(0.62, 0.3, 0.3), Color("3d6b2d"), 1.0, false, 41, -0.6)
	m.blob(Transform3D.IDENTITY, Vector3(0.5, 0.22, 0.02), Vector3(0.6, 0.28, 0.3), Color("467632"), 1.0, false, 42, -0.6)
	return m.commit()


## Post-and-rail fence: two metres of rail along local +X from a post at the origin.
static func _fence() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var wood := Color("b8aa90")
	m.box(t, Vector3(0, 0.15, 0), Vector3(0.05, 0.32, 0.05), wood.darkened(0.12))
	m.box(t, Vector3(1.0, 0.13, 0), Vector3(0.04, 0.28, 0.04), wood.darkened(0.12))
	m.box(t, Vector3(1.0, 0.12, 0), Vector3(2.0, 0.035, 0.022), wood)
	m.box(t, Vector3(1.0, 0.24, 0), Vector3(2.0, 0.035, 0.022), wood)
	return m.commit()


static func _pole() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.cylinder(t, Vector3.ZERO, 0.035, 0.028, 1.2, 5, Color("7a6650"))
	m.box(t, Vector3(0, 1.12, 0), Vector3(0.04, 0.035, 0.46), Color("6d5a46"))
	for z: float in [-0.18, 0.0, 0.18]:
		m.box(t, Vector3(0, 1.16, z), Vector3(0.025, 0.04, 0.025), Color("e8e4da"))
	return m.commit()


static func _sheep() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	for x: float in [-0.045, 0.045]:
		for z: float in [-0.06, 0.06]:
			m.box(t, Vector3(x, 0.035, z), Vector3(0.022, 0.07, 0.022), Color("2d2a28"))
	m.blob(t, Vector3(0, 0.12, 0), Vector3(0.085, 0.07, 0.12), Color.WHITE, 1.0, false, 71)
	m.blob(t, Vector3(0, 0.14, 0.12), Vector3(0.035, 0.04, 0.05), Color("2d2a28"), 0.0, false, 72)
	return m.commit()


static func _cow() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	for x: float in [-0.05, 0.05]:
		for z: float in [-0.1, 0.1]:
			m.box(t, Vector3(x, 0.055, z), Vector3(0.035, 0.11, 0.035), Color("3a2f28"))
	m.box(t, Vector3(0, 0.165, 0), Vector3(0.14, 0.12, 0.3), Color.WHITE, 1.0)
	m.box(t, Vector3(0, 0.2, 0.19), Vector3(0.09, 0.09, 0.1), Color.WHITE, 1.0)
	m.box(t, Vector3(0, 0.18, 0.245), Vector3(0.07, 0.05, 0.02), Color("e7c7b5"))
	m.box(t, Vector3(0, 0.24, 0.18), Vector3(0.13, 0.02, 0.02), Color("e8e0cf"))
	return m.commit()


## Round hay bales lying on their sides: two side by side, or three for the starter.
static func _bales(starter: bool) -> ArrayMesh:
	var m := SceneryMesh.new()
	var spots: Array[Vector3] = [Vector3(-0.2, 0.0, 0.0), Vector3(0.2, 0.0, 0.05)]
	if starter:
		spots.append(Vector3(0.0, 0.3, 0.02))
	for spot: Vector3 in spots:
		for flip: float in [0.0, PI]:
			var axis := Transform3D(Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, PI * 0.5 + flip), spot + Vector3(0, 0.16, 0))
			m.cylinder(axis, Vector3.ZERO, 0.165, 0.16, 0.15, 9, Color("d2ad5e"), 0.0, true)
	return m.commit()


static func _tractor() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var paint := Color("3f8a3a")
	m.box(t, Vector3(0, 0.17, 0.1), Vector3(0.14, 0.12, 0.3), paint)
	m.box(t, Vector3(0, 0.27, -0.08), Vector3(0.18, 0.04, 0.18), paint.darkened(0.2))
	m.box(t, Vector3(0, 0.38, -0.08), Vector3(0.17, 0.18, 0.15), Color("cfe0e6"))
	m.box(t, Vector3(0, 0.48, -0.08), Vector3(0.2, 0.025, 0.19), Color("f2c63d"))
	m.box(t, Vector3(0.04, 0.3, 0.2), Vector3(0.02, 0.12, 0.02), Color("2b2b2b"))
	for side: float in [-1.0, 1.0]:
		var rear := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * 0.12, 0.13, -0.08))
		m.cylinder(rear, Vector3(0, -0.04, 0), 0.13, 0.13, 0.08, 8, Color("2a2a2a"))
		var front := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * 0.09, 0.07, 0.2))
		m.cylinder(front, Vector3(0, -0.03, 0), 0.07, 0.07, 0.06, 8, Color("2a2a2a"))
	return m.commit()


static func _duck() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.blob(t, Vector3(0, 0.05, 0), Vector3(0.045, 0.035, 0.07), Color("f7f4ec"), 0.0, false, 1)
	m.blob(t, Vector3(0, 0.1, -0.05), Vector3(0.025, 0.028, 0.025), Color("f7f4ec"), 0.0, false, 2)
	m.box(t, Vector3(0, 0.095, -0.08), Vector3(0.015, 0.01, 0.025), Color("e8a33a"))
	return m.commit()


## Small timber rowboat with painted sides (tinted) and a pair of oars.
static func _boat() -> ArrayMesh:
	var m := SceneryMesh.new()
	var length: float = 1.1
	var segments: int = 7
	m.pivot(Vector3(0, 0.05, 0))
	for i: int in range(segments):
		var z0: float = -length * 0.5 + length * float(i) / segments
		var z1: float = -length * 0.5 + length * float(i + 1) / segments
		var w0: float = 0.2 * pow(sin(PI * float(i) / segments), 0.55)
		var w1: float = 0.2 * pow(sin(PI * float(i + 1) / segments), 0.55)
		for side: float in [-1.0, 1.0]:
			m.quad(Vector3(side * w0, 0.12, z0), Vector3(side * w1, 0.12, z1), Vector3(side * w1 * 0.5, -0.03, z1), Vector3(side * w0 * 0.5, -0.03, z0), Color.WHITE, 1.0)
		m.quad(Vector3(-w0 * 0.85, 0.05, z0), Vector3(w0 * 0.85, 0.05, z0), Vector3(w1 * 0.85, 0.05, z1), Vector3(-w1 * 0.85, 0.05, z1), Color("a27b52"))
	m.box(Transform3D.IDENTITY, Vector3(0, 0.09, 0.05), Vector3(0.34, 0.025, 0.08), Color("8a6a48"))
	m.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.05, 0.12, 0.05)), Vector3.ZERO, Vector3(0.5, 0.015, 0.03), Color("c9a87a"))
	return m.commit()


## Weatherboard cottage: tinted walls with board lines, an iron roof, a front
## verandah on white posts, a door, windows that light at night and a chimney.
## Front faces local +Z at z = 0; the house extends to z = -1.
static func _cottage(roof: Color) -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.box(t, Vector3(0, 0.31, -0.55), Vector3(1.3, 0.62, 1.0), Color.WHITE, 1.0)
	for y: float in [0.14, 0.28, 0.42]:
		m.box(t, Vector3(0, y, -0.049), Vector3(1.3, 0.012, 0.012), Color(0.82, 0.82, 0.82), 1.0)
	m.gable(t, Vector3(0, 0.62, -0.55), Vector3(1.46, 0.42, 1.2), roof, Color.WHITE, 1.0)
	m.box(Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 0.55, -0.05)), Vector3(0, 0, 0.24), Vector3(1.4, 0.03, 0.5), roof.lightened(0.12))
	for x: float in [-0.64, -0.2, 0.2, 0.64]:
		m.box(t, Vector3(x, 0.27, 0.38), Vector3(0.04, 0.5, 0.04), TRIM)
	m.box(t, Vector3(0, 0.025, 0.17), Vector3(1.36, 0.05, 0.46), Color("a7845d"))
	m.box(t, Vector3(0.12, 0.21, -0.045), Vector3(0.17, 0.34, 0.02), Color("7c3a30"))
	for x: float in [-0.38, 0.42]:
		m.box(t, Vector3(x, 0.33, -0.048), Vector3(0.27, 0.23, 0.014), TRIM)
		m.box(t, Vector3(x, 0.33, -0.042), Vector3(0.21, 0.17, 0.014), GLASS, 2.0)
	for x: float in [-0.652, 0.652]:
		m.box(t, Vector3(x, 0.33, -0.62), Vector3(0.012, 0.18, 0.26), GLASS, 2.0)
	m.box(t, Vector3(0.38, 0.86, -0.78), Vector3(0.13, 0.36, 0.13), Color("9c4a36"))
	return m.commit()


## Red-brick bungalow with a terracotta roof, white trim and a little gabled porch.
static func _brick_house() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var brick := Color("a9573f")
	m.box(t, Vector3(0, 0.3, -0.55), Vector3(1.2, 0.6, 1.0), brick)
	m.box(t, Vector3(0, 0.02, -0.55), Vector3(1.24, 0.04, 1.04), Color("7d3e2e"))
	m.gable(t, Vector3(0, 0.6, -0.55), Vector3(1.36, 0.44, 1.2), Color("c66a3c"), brick)
	m.box(t, Vector3(-0.26, 0.24, -0.02), Vector3(0.36, 0.48, 0.1), brick)
	m.gable(t, Vector3(-0.26, 0.48, -0.02), Vector3(0.46, 0.18, 0.18), Color("c66a3c"), brick)
	m.box(t, Vector3(-0.26, 0.19, 0.035), Vector3(0.16, 0.3, 0.02), Color("2f4f5f"))
	for x: float in [0.18, 0.42]:
		m.box(t, Vector3(x, 0.32, -0.048), Vector3(0.2, 0.25, 0.014), TRIM)
		m.box(t, Vector3(x, 0.32, -0.042), Vector3(0.15, 0.19, 0.014), GLASS, 2.0)
	m.box(t, Vector3(0.602, 0.32, -0.6), Vector3(0.012, 0.18, 0.3), GLASS, 2.0)
	m.box(t, Vector3(-0.36, 0.84, -0.8), Vector3(0.12, 0.32, 0.12), brick.darkened(0.1))
	return m.commit()


## Main-street shop: two storeys behind a tinted parapet, a lit shopfront and a
## street verandah on posts over the footpath. Front at z = 0, depth 1.3.
static func _shop() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.box(t, Vector3(0, 0.55, -0.65), Vector3(0.98, 1.1, 1.3), Color.WHITE, 1.0)
	m.box(t, Vector3(0, 1.2, -0.03), Vector3(1.0, 0.2, 0.06), Color.WHITE, 1.0)
	m.box(t, Vector3(0, 1.31, -0.03), Vector3(1.02, 0.03, 0.08), TRIM)
	m.box(t, Vector3(0, 1.1, -0.7), Vector3(0.94, 0.04, 1.2), Color("8d949a"))
	m.box(t, Vector3(0, 0.25, -0.004), Vector3(0.84, 0.42, 0.02), Color("37434c"))
	m.box(t, Vector3(-0.12, 0.27, 0.004), Vector3(0.5, 0.34, 0.012), GLASS, 2.0)
	m.box(t, Vector3(0.3, 0.22, 0.004), Vector3(0.16, 0.36, 0.012), Color("5b3a2c"))
	for x: float in [-0.27, 0.27]:
		m.box(t, Vector3(x, 0.8, -0.002), Vector3(0.22, 0.28, 0.014), TRIM)
		m.box(t, Vector3(x, 0.8, 0.004), Vector3(0.17, 0.22, 0.014), GLASS, 2.0)
	m.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.58, 0.0)), Vector3(0, 0, 0.36), Vector3(1.0, 0.03, 0.72), Color("6f8b7d"))
	m.box(t, Vector3(0, 0.6, 0.71), Vector3(1.0, 0.06, 0.02), Color("e9e2cf"))
	for x: float in [-0.46, 0.46]:
		m.box(t, Vector3(x, 0.28, 0.7), Vector3(0.035, 0.56, 0.035), Color("2f4f44"))
	return m.commit()


## Stone church with a slate roof, a square tower and a tall spire. Tower front at
## local +Z; the nave runs back along -Z.
static func _church() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var stone := Color("e4dccb")
	var slate := Color("59616d")
	m.box(t, Vector3(0, 0.45, -1.55), Vector3(1.2, 0.9, 2.3), stone)
	m.gable(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), Vector3(1.55, 0.9, 0), Vector3(2.5, 0.72, 1.4), slate, stone)
	m.box(t, Vector3(0, 0.78, -0.2), Vector3(0.62, 1.56, 0.62), stone)
	m.box(t, Vector3(0, 1.58, -0.2), Vector3(0.7, 0.06, 0.7), stone.darkened(0.1))
	m.cylinder(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 1.6, -0.2)), Vector3.ZERO, 0.46, 0.0, 1.45, 4, slate)
	m.box(t, Vector3(0, 3.16, -0.2), Vector3(0.03, 0.22, 0.03), Color("e8c75a"))
	m.box(t, Vector3(0, 3.2, -0.2), Vector3(0.13, 0.03, 0.03), Color("e8c75a"))
	m.box(t, Vector3(0, 0.25, 0.112), Vector3(0.22, 0.42, 0.02), Color("5b3a2c"))
	m.box(t, Vector3(0, 1.1, 0.112), Vector3(0.18, 0.26, 0.02), GLASS, 2.0)
	m.box(t, Vector3(0, 1.36, 0.115), Vector3(0.2, 0.2, 0.02), Color("f6f2e6"))
	for z: float in [-0.85, -1.35, -1.85, -2.35]:
		for x: float in [-0.605, 0.605]:
			m.box(t, Vector3(x, 0.48, z), Vector3(0.015, 0.36, 0.14), Color("5b6f96"), 2.0)
	return m.commit()


## Red barn (tinted) with an iron roof, white corner trim and a braced double door.
## Door at local +Z; the barn runs back along -Z.
static func _barn() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.box(t, Vector3(0, 0.42, -1.0), Vector3(1.4, 0.84, 2.0), Color.WHITE, 1.0)
	m.gable(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), Vector3(1.0, 0.84, 0), Vector3(2.16, 0.58, 1.56), Color("5c636b"), Color.WHITE, 1.0)
	for x: float in [-0.69, 0.69]:
		m.box(t, Vector3(x, 0.42, 0.005), Vector3(0.05, 0.84, 0.03), TRIM)
	m.box(t, Vector3(0, 0.3, 0.004), Vector3(0.66, 0.6, 0.02), Color(0.78, 0.78, 0.78), 1.0)
	m.box(t, Vector3(0, 0.3, 0.016), Vector3(0.66, 0.035, 0.012), TRIM)
	m.box(Transform3D(Basis(Vector3.BACK, 0.74), Vector3(0, 0.3, 0.018)), Vector3.ZERO, Vector3(0.86, 0.03, 0.012), TRIM)
	m.box(Transform3D(Basis(Vector3.BACK, -0.74), Vector3(0, 0.3, 0.018)), Vector3.ZERO, Vector3(0.86, 0.03, 0.012), TRIM)
	m.box(t, Vector3(0, 0.98, 0.006), Vector3(0.24, 0.2, 0.02), TRIM)
	m.box(t, Vector3(0, 0.98, 0.014), Vector3(0.18, 0.14, 0.012), GLASS, 2.0)
	return m.commit()


static func _silos() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var steel := Color("c9ced3")
	for spot: Vector4 in [Vector4(0, 0, 0, 0.3), Vector4(0.66, 0, 0.12, 0.25)]:
		var base := Vector3(spot.x, 0, spot.z)
		var height: float = 1.7 if spot.w > 0.28 else 1.4
		m.cylinder(t, base, spot.w, spot.w, height, 10, steel, 0.0, false)
		m.cylinder(t, base + Vector3(0, height, 0), spot.w + 0.02, 0.0, 0.3, 10, Color("aab1b8"))
		for y: float in [0.5, 1.0]:
			m.cylinder(t, base + Vector3(0, y, 0), spot.w + 0.012, spot.w + 0.012, 0.03, 10, Color("9fa7ae"), 0.0, false)
	return m.commit()


## Open-fronted machinery shed (tinted iron).
static func _shed() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.box(t, Vector3(0, 0.3, -0.55), Vector3(1.8, 0.6, 1.1), Color.WHITE, 1.0)
	m.gable(t, Vector3(0, 0.6, -0.55), Vector3(1.9, 0.2, 1.22), Color("8c959c"), Color.WHITE, 1.0)
	m.box(t, Vector3(0, 0.26, -0.004), Vector3(1.5, 0.5, 0.02), Color("2f3337"))
	return m.commit()


## Windpump: a tapering steel lattice tower with a tail vane, beside a round tank.
## The fan is a separate rotor (_windpump_fan) at (0, 1.68, 0.13).
static func _windpump() -> ArrayMesh:
	var m := SceneryMesh.new()
	var steel := Color("b9bfc4")
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var foot := Vector3(corner.x * 0.2, 0.0, corner.y * 0.2)
		var top := Vector3(corner.x * 0.04, 1.6, corner.y * 0.04)
		var leg: Vector3 = top - foot
		m.cylinder(Transform3D(Basis(Quaternion(Vector3.UP, leg.normalized())), foot), Vector3.ZERO, 0.018, 0.014, leg.length(), 4, steel)
	for y: float in [0.5, 1.05]:
		var half: float = lerpf(0.2, 0.04, y / 1.6)
		m.box(Transform3D.IDENTITY, Vector3(0, y, 0), Vector3(half * 2.0 + 0.02, 0.02, half * 2.0 + 0.02), steel.darkened(0.1))
	m.box(Transform3D.IDENTITY, Vector3(0, 1.66, 0.02), Vector3(0.08, 0.08, 0.2), Color("8f969c"))
	m.box(Transform3D.IDENTITY, Vector3(0, 1.68, -0.32), Vector3(0.012, 0.03, 0.4), steel)
	m.box(Transform3D.IDENTITY, Vector3(0, 1.7, -0.52), Vector3(0.012, 0.18, 0.2), Color("d9dde0"))
	m.cylinder(Transform3D.IDENTITY, Vector3(0.55, 0, 0.35), 0.3, 0.3, 0.36, 10, Color("c8cdd2"), 0.0, false)
	m.cylinder(Transform3D.IDENTITY, Vector3(0.55, 0.36, 0.35), 0.31, 0.0, 0.1, 10, Color("aeb5bb"))
	return m.commit()


## Fan for the windpump: blades in the local XY plane, turning about local Z.
static func _windpump_fan() -> ArrayMesh:
	var m := SceneryMesh.new()
	for i: int in range(12):
		var angle: float = TAU * float(i) / 12.0
		var blade := Transform3D(Basis(Vector3.BACK, angle) * Basis(Vector3.UP, 0.35), Vector3.ZERO)
		m.box(blade, Vector3(0, 0.2, 0), Vector3(0.07, 0.24, 0.008), Color("e6e9eb"))
	m.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), Vector3(0, -0.02, 0), 0.05, 0.05, 0.04, 8, Color("9aa1a7"))
	return m.commit()


## Wind turbine tower and nacelle; the rotor (_rotor) sits at (0, 5.05, 0.3).
static func _turbine() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var white := Color("eef0f1")
	m.cylinder(t, Vector3.ZERO, 0.13, 0.07, 5.0, 8, white)
	m.box(t, Vector3(0, 5.05, 0.0), Vector3(0.18, 0.18, 0.5), white)
	return m.commit()


static func _rotor() -> ArrayMesh:
	var m := SceneryMesh.new()
	var white := Color("f3f4f5")
	m.blob(Transform3D.IDENTITY, Vector3.ZERO, Vector3(0.11, 0.11, 0.14), white, 0.0, false, 81)
	for i: int in range(3):
		var blade := Transform3D(Basis(Vector3.BACK, TAU * float(i) / 3.0) * Basis(Vector3.UP, 0.25), Vector3.ZERO)
		m.box(blade, Vector3(0.02, 1.05, 0), Vector3(0.12, 2.0, 0.025), white)
		m.box(blade, Vector3(0.01, 2.1, 0), Vector3(0.07, 0.22, 0.02), white)
	return m.commit()


## Two-lane road bridge: a flat concrete deck on two piers with steel guard rails,
## sloping down to meet the painted highway on each bank. Spans local X.
static func _road_bridge() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var concrete := Color("cbc7bc")
	var tarmac := Color("55585e")
	var half: float = 3.9
	m.box(t, Vector3(0, -0.04, 0), Vector3(half * 2.0, 0.14, 1.62), concrete)
	m.box(t, Vector3(0, 0.032, 0), Vector3(half * 2.0, 0.012, 1.3), tarmac)
	for x: int in range(-7, 8, 2):
		m.box(t, Vector3(float(x) * 0.5, 0.04, 0), Vector3(0.45, 0.004, 0.05), Color("f0eee6"))
	for side: float in [-1.0, 1.0]:
		var ramp := Transform3D(Basis(Vector3.BACK, side * -0.13), Vector3(side * (half + 0.36), -0.06, 0))
		m.box(ramp, Vector3.ZERO, Vector3(0.76, 0.1, 1.62), concrete)
		m.box(ramp, Vector3(0, 0.055, 0), Vector3(0.76, 0.012, 1.3), tarmac)
		m.box(t, Vector3(0, 0.08, side * 0.76), Vector3(half * 2.0, 0.08, 0.06), concrete.lightened(0.1))
		m.box(t, Vector3(0, 0.2, side * 0.77), Vector3(half * 2.0, 0.04, 0.03), Color("b5bcc2"))
		for x: int in range(-7, 8):
			m.box(t, Vector3(float(x) * 0.55, 0.15, side * 0.77), Vector3(0.03, 0.1, 0.03), Color("9aa2a9"))
	for x: float in [-1.4, 1.4]:
		m.box(t, Vector3(x, -0.5, 0), Vector3(0.3, 0.8, 1.1), concrete.darkened(0.08))
	return m.commit()


# --- Starter props ----------------------------------------------------------------

## A big old river red gum: thick pale trunk with grey bark patches and a broad crown.
static func _big_gum() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var bark := Color("e2dccf")
	m.cylinder(t, Vector3.ZERO, 0.22, 0.15, 1.1, 7, bark)
	for i: int in range(4):
		var angle: float = TAU * float(i) / 4.0 + 0.3
		m.box(Transform3D(Basis(Vector3.UP, -angle), Vector3(cos(angle) * 0.17, 0.45 + 0.15 * float(i % 2), sin(angle) * 0.17)), Vector3.ZERO, Vector3(0.04, 0.3, 0.12), Color("b7ad9b"))
	for i: int in range(4):
		var angle: float = TAU * float(i) / 4.0 + 0.8
		var limb := Transform3D(Basis(Vector3.UP, -angle) * Basis(Vector3.FORWARD, 0.7 + 0.1 * float(i % 2)), Vector3(0, 0.95, 0))
		m.cylinder(limb, Vector3.ZERO, 0.1, 0.05, 0.9, 5, bark)
	var leaves: Array[Color] = [Color("557f3f"), Color("4b7339"), Color("628a47"), Color("517b3d")]
	var crown: Array[Vector4] = [Vector4(0, 2.0, 0, 0.7), Vector4(0.75, 1.75, 0.2, 0.55), Vector4(-0.7, 1.8, -0.15, 0.58),
		Vector4(0.15, 1.78, 0.75, 0.52), Vector4(-0.2, 1.85, -0.75, 0.55), Vector4(0.5, 2.2, -0.45, 0.45), Vector4(-0.45, 2.25, 0.4, 0.46)]
	for i: int in range(crown.size()):
		var c: Vector4 = crown[i]
		m.blob(t, Vector3(c.x, c.y, c.z), Vector3(c.w * 1.1, c.w * 0.55, c.w), leaves[i % leaves.size()], 0.0, true, i + 50)
	return m.commit()


## Country bus shelter facing local +Z, with a bench, a timetable and the stop sign.
static func _bus_stop() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var frame := Color("2f6f5a")
	m.box(t, Vector3(0, 0.02, 0), Vector3(0.8, 0.04, 0.42), Color("c9c4b6"))
	m.box(t, Vector3(0, 0.28, -0.14), Vector3(0.66, 0.42, 0.025), Color("b7d4df"))
	for x: float in [-0.33, 0.33]:
		m.box(t, Vector3(x, 0.26, -0.02), Vector3(0.03, 0.48, 0.28), Color("a9c7d2"))
		m.box(t, Vector3(x, 0.26, -0.14), Vector3(0.04, 0.5, 0.04), frame)
		m.box(t, Vector3(x, 0.26, 0.1), Vector3(0.04, 0.5, 0.04), frame)
	m.box(Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, 0.52, -0.02)), Vector3.ZERO, Vector3(0.76, 0.035, 0.38), frame)
	m.box(t, Vector3(0, 0.13, -0.08), Vector3(0.5, 0.035, 0.11), Color("a7845d"))
	m.box(t, Vector3(0.12, 0.33, -0.125), Vector3(0.16, 0.2, 0.01), Color("f4efe1"))
	m.cylinder(t, Vector3(0.48, 0, 0.12), 0.015, 0.015, 0.66, 5, Color("c8ccd0"))
	m.box(t, Vector3(0.48, 0.6, 0.12), Vector3(0.16, 0.16, 0.02), Color("2f8a57"))
	m.box(t, Vector3(0.48, 0.6, 0.132), Vector3(0.1, 0.03, 0.004), TRIM)
	return m.commit()


## Welcome sign: a framed board on two timber posts above a little flower bed. The
## lettering is a Label3D on the board (see _welcome_label).
static func _welcome_sign() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	for x: float in [-0.36, 0.36]:
		m.box(t, Vector3(x, 0.26, 0), Vector3(0.05, 0.52, 0.05), TIMBER)
	m.box(t, Vector3(0, 0.44, 0), Vector3(0.9, 0.28, 0.04), Color("2f6f4a"))
	m.box(t, Vector3(0, 0.44, 0), Vector3(0.84, 0.22, 0.05), Color("f6f1e2"))
	m.box(t, Vector3(0, 0.6, 0), Vector3(0.94, 0.03, 0.06), TIMBER)
	m.blob(t, Vector3(-0.2, 0.07, 0.08), Vector3(0.2, 0.09, 0.12), Color("5c9b3c"), 0.0, false, 5, -0.5)
	m.blob(t, Vector3(0.18, 0.08, 0.08), Vector3(0.16, 0.1, 0.12), Color("d8558a"), 0.0, false, 6, -0.5)
	m.blob(t, Vector3(0.0, 0.07, 0.12), Vector3(0.12, 0.08, 0.1), Color("f2c14e"), 0.0, false, 7, -0.5)
	return m.commit()


## Rural letterbox: a little red box with a flag on a timber post, daisies at its foot.
static func _letterbox() -> ArrayMesh:
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	m.box(t, Vector3(0, 0.17, 0), Vector3(0.05, 0.34, 0.05), TIMBER)
	m.box(t, Vector3(0, 0.38, 0), Vector3(0.12, 0.1, 0.2), Color("c8453a"))
	m.gable(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), Vector3(0, 0.43, 0), Vector3(0.22, 0.06, 0.14), Color("a8352d"), Color("c8453a"))
	m.box(t, Vector3(0, 0.38, 0.101), Vector3(0.07, 0.02, 0.004), Color("2e2a28"))
	m.box(t, Vector3(0.065, 0.45, -0.04), Vector3(0.01, 0.12, 0.02), Color("3f3f3f"))
	m.box(t, Vector3(0.065, 0.5, -0.0), Vector3(0.01, 0.05, 0.07), Color("f2c14e"))
	m.blob(t, Vector3(0.1, 0.05, 0.08), Vector3(0.12, 0.07, 0.1), Color("5c9b3c"), 0.0, false, 11, -0.5)
	m.blob(t, Vector3(-0.08, 0.05, 0.1), Vector3(0.08, 0.06, 0.08), Color("f6f0e6"), 0.0, false, 12, -0.5)
	return m.commit()
