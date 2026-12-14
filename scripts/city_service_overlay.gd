class_name CityServiceOverlay
extends Node3D
## Five bounded batches; no processing, physics, labels or changes to city data.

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


func configure(library: MeshLibrary, count: int) -> void:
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
	_coverage_batch.multimesh.instance_count = mini(MAX_CELLS, coverage.size())
	for i: int in range(_coverage_batch.multimesh.instance_count):
		var point: Vector2i = coverage[i]
		_coverage_batch.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(point.x, 0.025, point.y)))
	for status: int in range(4):
		var matching: Array[Dictionary] = entries.filter(func(entry: Dictionary) -> bool: return entry.status == status)
		var mesh: MultiMesh = _batches[status].multimesh
		mesh.instance_count = mini(MAX_CELLS, matching.size())
		for i: int in range(mesh.instance_count):
			var entry: Dictionary = matching[i]
			var point: Vector2i = entry.cell
			mesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(point.x, _heights[int(entry.item)] + 0.045, point.y)))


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
