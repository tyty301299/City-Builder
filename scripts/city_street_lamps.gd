class_name CityStreetLamps
extends Node3D
## Street lamps along the city's roads: one MultiMesh of lamp posts (their heads glow
## through the scenery shader's lamp code), one of soft halo billboards and one of warm
## light pools on the road, both additive and driven by the `city_night` global. No
## real lights, so the Mobile renderer pays almost nothing at night.
##
## Lamps stand on every other road cell, on the kerb, at the drawn road height (the
## structures view's corner heights). The kit's lamp-post road keeps its own posts and
## only gains the glow. Rebuilt only when the road layout or its heights change: a
## building, a resident or the clock never rebuilds them. Purely visual.

const KERB: float = 0.44
const HEAD_HEIGHT: float = 0.6
const ARM: float = 0.15
const POOL_SIZE: float = 1.0
const HALO_SIZE: float = 0.48

## How many times the lamp layout was rebuilt (for checks).
var rebuild_count: int = 0
## Road cells that have one of our own posts.
var lamp_cells: Array[Vector2i] = []
## Every glowing lamp head in world space (own posts and kit lamp posts).
var heads := PackedVector3Array()
## Our own posts' transforms, one per lamp cell (MultiMesh data stays on the GPU).
var post_transforms: Array[Transform3D] = []

var _view: CityStructuresView
var _builder: Node3D
var _terrain: CityTerrain
var _signature: int = 0
var _dirty: bool = true
var _night: float = -1.0
var _posts := MultiMeshInstance3D.new()
var _halos := MultiMeshInstance3D.new()
var _pools := MultiMeshInstance3D.new()
static var _post_mesh: ArrayMesh


func _ready() -> void:
	_posts.name = "Posts"
	_posts.multimesh = _multimesh(_lamp_post())
	_posts.material_override = CityScenery._world().single_material
	_posts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_posts)
	var halo := ShaderMaterial.new()
	halo.shader = preload("res://sprites/lamp_glow.gdshader")
	halo.set_shader_parameter("mode", 0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_halos.name = "Halos"
	_halos.multimesh = _multimesh(quad)
	_halos.material_override = halo
	_halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halos)
	var pool := halo.duplicate() as ShaderMaterial
	pool.set_shader_parameter("mode", 1)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_pools.name = "Pools"
	_pools.multimesh = _multimesh(plane)
	_pools.material_override = pool
	_pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pools)
	set_night(0.0)


## Follow a structures view (the player's city or the menu backdrop).
func watch(builder: Node3D, view: CityStructuresView) -> void:
	if builder != _builder:
		if _builder != null and _builder.changed.is_connected(mark_dirty):
			_builder.changed.disconnect(mark_dirty)
		_builder = builder
		if _builder != null:
			_builder.changed.connect(mark_dirty)
	if view != _view:
		_view = view
		var terrain: CityTerrain = view.terrain if view != null else null
		if terrain != _terrain:
			if _terrain != null and _terrain.changed.is_connected(_on_terrain_changed):
				_terrain.changed.disconnect(_on_terrain_changed)
			_terrain = terrain
			if _terrain != null:
				_terrain.changed.connect(_on_terrain_changed)
	mark_dirty()


func mark_dirty() -> void:
	_dirty = true


func _on_terrain_changed(_rect: Rect2i) -> void:
	_dirty = true


## Halos and pools show only after dusk; the posts are always there.
func set_night(night: float) -> void:
	if absf(night - _night) < 0.001:
		return
	_night = night
	var lit: bool = night > 0.02
	_halos.visible = lit
	_pools.visible = lit


func _process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		refresh()


## Rebuild if the roads changed; returns whether it did. Cheap when nothing changed:
## one pass over the road cells to hash their layout and drawn heights.
func refresh() -> bool:
	if _view == null or not is_instance_valid(_view):
		return false
	var roads: Array[Vector2i] = _view.road_cells()
	roads.sort()
	var gridmap: GridMap = _view.gridmap
	var signature: int = roads.size()
	for cell: Vector2i in roads:
		var key := Vector3i(cell.x, 0, cell.y)
		signature = hash([signature, cell, gridmap.get_cell_item(key), gridmap.get_cell_item_orientation(key), _corners(cell)])
	if signature == _signature and rebuild_count > 0:
		return false
	_signature = signature
	_rebuild(roads, gridmap)
	rebuild_count += 1
	return true


func _corners(cell: Vector2i) -> PackedFloat32Array:
	var corners: PackedFloat32Array = _view.corners(cell)
	for k: int in range(corners.size()):
		corners[k] = snappedf(corners[k], 0.005)
	return corners


func _rebuild(roads: Array[Vector2i], gridmap: GridMap) -> void:
	var road_set: Dictionary = {}
	for cell: Vector2i in roads:
		road_set[cell] = true
	var posts: Array[Transform3D] = []
	var halos: Array[Transform3D] = []
	var pools: Array[Transform3D] = []
	lamp_cells.clear()
	heads.clear()
	for cell: Vector2i in roads:
		var key := Vector3i(cell.x, 0, cell.y)
		var item: int = gridmap.get_cell_item(key)
		var corners: PackedFloat32Array = _corners(cell)
		if _is_lamp_road(item):
			# The kit's lamp-post road: glow at both of its heads, across the road.
			var basis: Basis = gridmap.get_basis_with_orthogonal_index(gridmap.get_cell_item_orientation(key))
			for side: float in [-1.0, 1.0]:
				var foot: Vector3 = basis * Vector3(side * 0.29, 0.0, 0.0)
				var head := Vector3(cell.x + foot.x, _height(corners, foot.x, foot.z) + 0.48, cell.y + foot.z)
				_add_glow(halos, pools, head, basis * Vector3(-side, 0.0, 0.0), corners, cell)
			continue
		if posmod(cell.x + cell.y, 2) != 0:
			continue
		var along_x: bool = road_set.has(cell + Vector2i(1, 0)) or road_set.has(cell + Vector2i(-1, 0))
		var along_z: bool = road_set.has(cell + Vector2i(0, 1)) or road_set.has(cell + Vector2i(0, -1))
		var offset := Vector2(0.0, KERB)
		if along_z and not along_x:
			offset = Vector2(KERB, 0.0)
		elif along_x and along_z:
			# Junctions and bends: tuck the lamp into a corner of the kerb.
			offset = Vector2(KERB, KERB) * 0.92
		var inward := Vector3(-offset.x, 0.0, -offset.y).normalized()
		var foot_y: float = _height(corners, offset.x, offset.y)
		var foot := Vector3(cell.x + offset.x, foot_y + 0.03, cell.y + offset.y)
		var yaw: float = atan2(-inward.z, inward.x)
		posts.append(Transform3D(Basis(Vector3.UP, yaw), foot))
		lamp_cells.append(cell)
		_add_glow(halos, pools, foot + Vector3(0.0, HEAD_HEIGHT - 0.03, 0.0) + inward * ARM, inward, corners, cell)
	post_transforms = posts
	_fill(_posts.multimesh, posts)
	_fill(_halos.multimesh, halos)
	_fill(_pools.multimesh, pools)


func _add_glow(halos: Array[Transform3D], pools: Array[Transform3D], head: Vector3, inward: Vector3, corners: PackedFloat32Array, cell: Vector2i) -> void:
	heads.append(head)
	halos.append(Transform3D(Basis.from_scale(Vector3.ONE * HALO_SIZE), head))
	# The pool lies on the road plane under the head, a little toward the middle.
	var spot := Vector2(head.x - cell.x, head.z - cell.y) + Vector2(inward.x, inward.z) * 0.12
	spot = spot.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	var dx: float = ((corners[1] - corners[0]) + (corners[3] - corners[2])) * 0.5
	var dz: float = ((corners[2] - corners[0]) + (corners[3] - corners[1])) * 0.5
	var normal := Vector3(-dx, 1.0, -dz).normalized()
	var tilt := Basis(Quaternion(Vector3.UP, normal))
	pools.append(Transform3D(tilt * Basis.from_scale(Vector3(POOL_SIZE, 1.0, POOL_SIZE)), Vector3(cell.x + spot.x, _height(corners, spot.x, spot.y) + 0.07, cell.y + spot.y)))


## Drawn road height at (u, v) metres from the cell centre (corners: -x-z, +x-z, -x+z, +x+z).
static func _height(corners: PackedFloat32Array, u: float, v: float) -> float:
	var a: float = clampf(u + 0.5, 0.0, 1.0)
	var b: float = clampf(v + 0.5, 0.0, 1.0)
	return lerpf(lerpf(corners[0], corners[1], a), lerpf(corners[2], corners[3], a), b)


func _is_lamp_road(item: int) -> bool:
	if _builder == null or item < 0 or item >= _builder.structures.size():
		return false
	var structure: Structure = _builder.structures[item]
	return structure.model != null and structure.model.resource_path.get_file().contains("lightposts")


static func _multimesh(mesh: Mesh) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	return multimesh


static func _fill(multimesh: MultiMesh, transforms: Array[Transform3D]) -> void:
	multimesh.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		multimesh.set_instance_transform(i, transforms[i])


## Slim modern lamp post: dark green pole, an arm along local +X and a lit head.
static func _lamp_post() -> ArrayMesh:
	if _post_mesh != null:
		return _post_mesh
	var m := SceneryMesh.new()
	var t := Transform3D.IDENTITY
	var paint := Color("33463f")
	m.cylinder(t, Vector3.ZERO, 0.03, 0.03, 0.05, 6, paint.darkened(0.2))
	m.cylinder(t, Vector3.ZERO, 0.016, 0.012, HEAD_HEIGHT + 0.03, 5, paint)
	m.box(t, Vector3(ARM * 0.5, HEAD_HEIGHT + 0.02, 0), Vector3(ARM + 0.02, 0.018, 0.018), paint)
	m.box(t, Vector3(ARM, HEAD_HEIGHT, 0), Vector3(0.1, 0.03, 0.06), Color("5a6a64"))
	m.box(t, Vector3(ARM, HEAD_HEIGHT - 0.018, 0), Vector3(0.08, 0.008, 0.045), Color("fff1c8"), 3.0)
	_post_mesh = m.commit()
	return _post_mesh
