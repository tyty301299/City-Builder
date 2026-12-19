class_name CityMeshBaker
extends RefCounted
## Flatten all mesh parts and local transforms for GridMap's single-mesh items.
## Kenney kit parts (roads, pavement, park tiles) keep their colormap but are warmed a
## touch, so their lavender greys sit with the modern toy palette.

## Multiplies the kit colormap: lavender greys become neutral, white lines cream.
const KIT_TINT := Color(1.0, 0.97, 0.88)

static var _tinted: Dictionary = {}


static func kit_material(material: Material) -> Material:
	if not material is StandardMaterial3D or (material as StandardMaterial3D).albedo_texture == null:
		return material
	var key: int = material.get_instance_id()
	if not _tinted.has(key):
		var tinted := (material as StandardMaterial3D).duplicate() as StandardMaterial3D
		tinted.albedo_color = tinted.albedo_color * KIT_TINT
		_tinted[key] = tinted
	return _tinted[key]


static func bake(scene: PackedScene) -> ArrayMesh:
	var instance: Node = scene.instantiate()
	var result := ArrayMesh.new()
	_append(instance, Transform3D.IDENTITY, result)
	instance.free()
	return result


static func _append(node: Node, parent_transform: Transform3D, result: ArrayMesh) -> void:
	var transform: Transform3D = parent_transform
	if node is Node3D:
		transform = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D:
		var visual := node as MeshInstance3D
		if visual.mesh != null:
			for surface: int in range(visual.mesh.get_surface_count()):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				tool.append_from(visual.mesh, surface, transform)
				var material: Material = visual.get_surface_override_material(surface)
				if material == null:
					material = visual.material_override if visual.material_override != null else visual.mesh.surface_get_material(surface)
				tool.set_material(kit_material(material))
				tool.commit(result)
	for child: Node in node.get_children():
		_append(child, transform, result)


# --- Road tiles on sculpted land --------------------------------------------------

## Longest horizontal triangle edge kept when a tile must bend over a twisted patch.
## Half a cell keeps the bend within 3 cm of the patch (the road rides 6 cm above the
## drawn land), so roads never cut through hills at a quarter of the triangles.
const BEND_EDGE: float = 0.51

static var _oriented: Dictionary = {}


## Surfaces of `mesh` rotated by `basis`, as plain arrays ready to deform:
## [{material, vertices, normals, uvs, indices}]. With `subdivide`, long triangles are
## split until every horizontal edge is at most BEND_EDGE. Cached per mesh and basis.
static func oriented_surfaces(mesh: Mesh, basis: Basis, subdivide: bool) -> Array:
	var key: String = "%d|%s|%s" % [mesh.get_instance_id(), basis, subdivide]
	if _oriented.has(key):
		return _oriented[key]
	var result: Array = []
	for surface: int in range(mesh.get_surface_count()):
		var source: Array = mesh.surface_get_arrays(surface)
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var source_vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
		var source_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL] if source[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = source[Mesh.ARRAY_TEX_UV] if source[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX] if source[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		for i: int in range(source_vertices.size()):
			vertices.append(basis * source_vertices[i])
			normals.append((basis * source_normals[i]).normalized() if i < source_normals.size() else Vector3.UP)
		if uvs.size() != vertices.size():
			uvs.resize(vertices.size())
		if indices.is_empty():
			for i: int in range(vertices.size()):
				indices.append(i)
		var entry: Dictionary = {"material": mesh.surface_get_material(surface), "vertices": vertices, "normals": normals, "uvs": uvs, "indices": indices}
		if subdivide:
			entry = _subdivided(entry)
		result.append(entry)
	_oriented[key] = result
	return result


static func _subdivided(entry: Dictionary) -> Dictionary:
	var vertices: PackedVector3Array = entry.vertices
	var normals: PackedVector3Array = entry.normals
	var uvs: PackedVector2Array = entry.uvs
	var indices: PackedInt32Array = entry.indices
	var out_vertices := PackedVector3Array()
	var out_normals := PackedVector3Array()
	var out_uvs := PackedVector2Array()
	var stack: Array = []
	for t: int in range(0, indices.size() - 2, 3):
		var triangle: Array = []
		for k: int in range(3):
			var index: int = indices[t + k]
			triangle.append([vertices[index], normals[index], uvs[index]])
		stack.append(triangle)
	while not stack.is_empty():
		var triangle: Array = stack.pop_back()
		var longest: int = -1
		var length: float = BEND_EDGE * BEND_EDGE
		for k: int in range(3):
			var a: Vector3 = triangle[k][0]
			var b: Vector3 = triangle[(k + 1) % 3][0]
			var edge: float = Vector2(a.x - b.x, a.z - b.z).length_squared()
			if edge > length:
				length = edge
				longest = k
		if longest < 0:
			for corner: Array in triangle:
				out_vertices.append(corner[0])
				out_normals.append(corner[1])
				out_uvs.append(corner[2])
			continue
		var p: Array = triangle[longest]
		var q: Array = triangle[(longest + 1) % 3]
		var r: Array = triangle[(longest + 2) % 3]
		var middle: Array = [(p[0] + q[0]) * 0.5, ((p[1] + q[1]) * 0.5).normalized(), (p[2] + q[2]) * 0.5]
		# Same winding as p -> q -> r on both halves.
		stack.append([p, middle, r])
		stack.append([middle, q, r])
	var out_indices := PackedInt32Array()
	out_indices.resize(out_vertices.size())
	for i: int in range(out_vertices.size()):
		out_indices[i] = i
	return {"material": entry.material, "vertices": out_vertices, "normals": out_normals, "uvs": out_uvs, "indices": out_indices}


## Append a tile centred at (x, z) whose ground follows the bilinear patch through
## `corners` (-x-z, +x-z, -x+z, +x+z), minus `base`. Every vertex is lifted by the
## patch height under it, so upright parts stay upright, and normals follow the slope.
static func append_deformed(target: Dictionary, entry: Dictionary, x: float, z: float, corners: PackedFloat32Array, base: float = 0.0) -> void:
	var vertices: PackedVector3Array = entry.vertices
	var normals: PackedVector3Array = entry.normals
	# Take the arrays out of the dictionary while growing them, so they are not copied.
	var out_vertices: PackedVector3Array = target.vertices
	var out_normals: PackedVector3Array = target.normals
	var out_uvs: PackedVector2Array = target.uvs
	var out_indices: PackedInt32Array = target.indices
	target.vertices = null
	target.normals = null
	target.uvs = null
	target.indices = null
	var start: int = out_vertices.size()
	var c0: float = corners[0] - base
	var c1: float = corners[1] - base
	var c2: float = corners[2] - base
	var c3: float = corners[3] - base
	var count: int = vertices.size()
	out_vertices.resize(start + count)
	out_normals.resize(start + count)
	for i: int in range(count):
		var p: Vector3 = vertices[i]
		var u: float = clampf(p.x + 0.5, 0.0, 1.0)
		var w: float = clampf(p.z + 0.5, 0.0, 1.0)
		var h: float = lerpf(lerpf(c0, c1, u), lerpf(c2, c3, u), w)
		out_vertices[start + i] = Vector3(x + p.x, p.y + h, z + p.z)
		var n: Vector3 = normals[i]
		var hx: float = lerpf(c1 - c0, c3 - c2, w)
		var hz: float = lerpf(c2 - c0, c3 - c1, u)
		out_normals[start + i] = Vector3(n.x - hx * n.y, n.y, n.z - hz * n.y).normalized()
	out_uvs.append_array(entry.uvs)
	var indices: PackedInt32Array = entry.indices
	var base_index: int = out_indices.size()
	out_indices.resize(base_index + indices.size())
	for i: int in range(indices.size()):
		out_indices[base_index + i] = start + indices[i]
	target.vertices = out_vertices
	target.normals = out_normals
	target.uvs = out_uvs
	target.indices = out_indices


static func new_target(material: Material = null) -> Dictionary:
	return {"material": material, "vertices": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(), "indices": PackedInt32Array()}


## One surface from a target filled by append_deformed, or null when it is empty.
static func commit(target: Dictionary, mesh: ArrayMesh = null) -> ArrayMesh:
	if (target.indices as PackedInt32Array).is_empty():
		return mesh
	if mesh == null:
		mesh = ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = target.vertices
	arrays[Mesh.ARRAY_NORMAL] = target.normals
	arrays[Mesh.ARRAY_TEX_UV] = target.uvs
	arrays[Mesh.ARRAY_INDEX] = target.indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if target.material != null:
		mesh.surface_set_material(mesh.get_surface_count() - 1, target.material)
	return mesh


## True when the patch through four corners bends (is not a plane).
static func is_twisted(corners: PackedFloat32Array) -> bool:
	return absf(corners[0] + corners[3] - corners[1] - corners[2]) > 0.01
