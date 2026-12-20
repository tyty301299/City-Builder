class_name CityServiceOverlay
extends Node3D
## Five bounded batches; no processing, physics, labels or changes to city data.
## On sculpted land every tile and symbol sits on its cell's pad (the land height
## there); coverage tiles on open slopes tilt with the cell so they never sink.

const COLORS: Array[Color] = [Color("25996b"), Color("e4ae32"), Color("dc6551"), Color("478fca")]
const MAX_CELLS: int = 1024

var layer: String = ""
var entries: Array[Dictionary] = []
var _batches: Array[MultiMeshInstance3D] = []
var _heights: Array[float] = []
var _signature: Array = []
var rebuild_count: int = 0
var coverage: Array[Vector2i] = []
var _coverage_batch: MultiMeshInstance3D
## Sculpted land; found through the host's Builder, or set directly. Null = flat.
var terrain: CityTerrain:
	set(value):
		if terrain != null and terrain.changed.is_connected(_on_terrain_changed):
			terrain.changed.disconnect(_on_terrain_changed)
		terrain = value
		if terrain != null:
			terrain.changed.connect(_on_terrain_changed)
var _layout_pending: bool = false


func configure(library: MeshLibrary, count: int) -> void:
	var host: Node = get_parent()
	if terrain == null and host != null and host.get("builder") is Node and host.builder.get("terrain") is CityTerrain:
		terrain = host.builder.terrain
	for i: int in range(count):
		_heights.append(library.get_item_mesh(i).get_aabb().end.y)
	for status: int in range(4):
		var batch := MultiMeshInstance3D.new()
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = COLORS[status]
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		batch.material_override = material
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = _symbol_mesh(status)
		add_child(batch)
		_batches.append(batch)
	_coverage_batch = MultiMeshInstance3D.new()
	_coverage_batch.multimesh = MultiMesh.new()
	_coverage_batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var tile := PlaneMesh.new()
	tile.size = Vector2(0.9, 0.9)
	_coverage_batch.multimesh.mesh = tile
	var coverage_material := StandardMaterial3D.new()
	coverage_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coverage_material.albedo_color = Color(0.22, 0.65, 0.43, 0.32)
	coverage_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_coverage_batch.material_override = coverage_material
	_coverage_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coverage_batch)
	visible = false


func update_view(selected_layer: String, map: DataMap, economy: CityEconomy, catalog: Array[Structure]) -> void:
	layer = selected_layer
	visible = not layer.is_empty()
	if layer.is_empty():
		return
	var next_entries: Array[Dictionary] = CityServiceView.entries(layer, map, economy, catalog)
	var next_coverage: Array[Vector2i] = []
	if layer == "parks":
		next_coverage = CityServiceView.park_coverage(map, catalog)
	var signature: Array = [layer, next_entries, next_coverage]
	if _signature == signature:
		return
	_signature = signature.duplicate(true)
	entries = next_entries
	coverage = next_coverage
	rebuild_count += 1
	_layout()


## Place the batches from the current entries; also re-run when the land moves.
func _layout() -> void:
	_layout_pending = false
	_coverage_batch.multimesh.instance_count = mini(MAX_CELLS, coverage.size())
	for i: int in range(_coverage_batch.multimesh.instance_count):
		var point: Vector2i = coverage[i]
		_coverage_batch.multimesh.set_instance_transform(i, _on_land(point, 0.025))
	for status: int in range(4):
		var matching: Array[Dictionary] = entries.filter(func(entry: Dictionary) -> bool: return entry.status == status)
		var mesh: MultiMesh = _batches[status].multimesh
		mesh.instance_count = mini(MAX_CELLS, matching.size())
		for i: int in range(mesh.instance_count):
			var entry: Dictionary = matching[i]
			mesh.set_instance_transform(i, symbol_transform(entry))


## A status symbol just above the structure's top, counting the cell's pad height.
func symbol_transform(entry: Dictionary) -> Transform3D:
	var point: Vector2i = entry.cell
	return Transform3D(Basis.IDENTITY, Vector3(point.x, pad_y(point) + _heights[int(entry.item)] + 0.045, point.y))


func pad_y(cell: Vector2i) -> float:
	return terrain.cell_height(cell) if terrain != null else 0.0


## A tile lying on a cell, on the plane through its four corners so it follows a slope
## instead of cutting into the uphill side. A twisted or humped cell lifts the tile by
## its largest gap to that plane, so the land never pokes through.
func _on_land(cell: Vector2i, lift: float) -> Transform3D:
	if terrain == null:
		return Transform3D(Basis.IDENTITY, Vector3(cell.x, lift, cell.y))
	var c: PackedFloat32Array = terrain.cell_corners(cell)
	var dx: float = ((c[1] + c[3]) - (c[0] + c[2])) * 0.5
	var dz: float = ((c[2] + c[3]) - (c[0] + c[1])) * 0.5
	var middle: float = (c[0] + c[1] + c[2] + c[3]) * 0.25
	var twist: float = absf(c[0] - c[1] - c[2] + c[3]) * 0.25
	var hump: float = terrain.height_at(cell.x, cell.y) - middle
	return Transform3D(Basis(Vector3(1.0, dx, 0.0), Vector3.UP, Vector3(0.0, dz, 1.0)), Vector3(cell.x, middle + lift + maxf(maxf(twist, hump), 0.0), cell.y))


func _on_terrain_changed(_rect: Rect2i) -> void:
	if _layout_pending or layer.is_empty():
		return
	_layout_pending = true
	_layout.call_deferred()


static func _symbol_mesh(status: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Raised outline and distinct centre symbols keep status readable without colour.
	for segment: Array in [[Vector2(-0.43, -0.43), Vector2(0.43, -0.43)], [Vector2(0.43, -0.43), Vector2(0.43, 0.43)], [Vector2(0.43, 0.43), Vector2(-0.43, 0.43)], [Vector2(-0.43, 0.43), Vector2(-0.43, -0.43)]]:
		_line(surface, segment[0], segment[1], 0.035)
	match status:
		CityServiceView.GOOD:
			_line(surface, Vector2(-0.18, 0), Vector2(-0.04, 0.16), 0.065)
			_line(surface, Vector2(-0.04, 0.16), Vector2(0.22, -0.18), 0.065)
		CityServiceView.WARNING:
			_line(surface, Vector2(-0.2, 0), Vector2(0.2, 0), 0.08)
		CityServiceView.BLOCKED:
			_line(surface, Vector2(-0.17, -0.17), Vector2(0.17, 0.17), 0.065)
			_line(surface, Vector2(-0.17, 0.17), Vector2(0.17, -0.17), 0.065)
		CityServiceView.SOURCE:
			_line(surface, Vector2(-0.2, 0), Vector2(0.2, 0), 0.065)
			_line(surface, Vector2(0, -0.2), Vector2(0, 0.2), 0.065)
	return surface.commit()


static func _line(surface: SurfaceTool, start: Vector2, end: Vector2, width: float) -> void:
	var normal: Vector2 = (end - start).normalized().orthogonal() * width / 2.0
	for point: Vector2 in [start - normal, start + normal, end + normal, start - normal, end + normal, end - normal]:
		surface.add_vertex(Vector3(point.x, 0, point.y))
