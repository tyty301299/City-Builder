class_name ToyMesh
extends RefCounted
## Bakes small authored prop scenes (cars, bikes, residents) into one
## vertex-coloured surface, so every prop costs a single draw call.
## Part colours come from each part's material; `recolor` swaps colours by
## node-name prefix and `skip` drops parts (hair and bag variants, limbs).
## Parts named Lamp* or Tail* are lights: their vertex alpha is 0, which the shared
## toy shader turns into a glow that follows the `city_night` global.

const MATERIAL: Material = preload("res://models/modern/toy_material.tres")
const LIGHT_PREFIXES: Array[String] = ["Lamp", "Tail"]

static var _cache: Dictionary = {}


## The shared toy material (buildings, vehicles, people, bridges): one shader, so
## everything in the city batches the same way and glows at night together.
static func material() -> Material:
	return MATERIAL


static func is_light(part_name: String) -> bool:
	for prefix: String in LIGHT_PREFIXES:
		if part_name.begins_with(prefix):
			return true
	return false


## `root` bakes only that child subtree, relative to its own pivot.
static func bake(scene: PackedScene, recolor: Dictionary = {}, skip: PackedStringArray = PackedStringArray(), root: String = "") -> ArrayMesh:
	var key: String = "%s|%s|%s|%s" % [scene.resource_path, recolor, skip, root]
	if _cache.has(key):
		return _cache[key]
	var instance: Node = scene.instantiate()
	var start: Node = instance if root.is_empty() else instance.get_node(root)
	var arrays: Dictionary = {"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "colors": PackedColorArray(), "indices": PackedInt32Array()}
	_append(start, Transform3D.IDENTITY, arrays, recolor, skip, true)
	instance.free()
	var surface: Array = []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = arrays.vertices
	surface[Mesh.ARRAY_NORMAL] = arrays.normals
	surface[Mesh.ARRAY_COLOR] = arrays.colors
	surface[Mesh.ARRAY_INDEX] = arrays.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	mesh.surface_set_material(0, material())
	_cache[key] = mesh
	return mesh


static func _append(node: Node, parent: Transform3D, arrays: Dictionary, recolor: Dictionary, skip: PackedStringArray, is_root: bool) -> void:
	if not is_root and skip.has(String(node.name)):
		return
	var transform: Transform3D = parent
	if node is Node3D and not is_root:
		transform = parent * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var visual := node as MeshInstance3D
		var color: Color = _color_of(visual)
		for prefix: String in recolor:
			if String(node.name).begins_with(prefix):
				color = recolor[prefix]
		color.a = 0.0 if is_light(String(node.name)) else 1.0
		var normal_basis: Basis = transform.basis.inverse().transposed()
		for surface_index: int in range(visual.mesh.get_surface_count()):
			var source: Array = visual.mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
			var base: int = arrays.vertices.size()
			for i: int in range(vertices.size()):
				arrays.vertices.append(transform * vertices[i])
				arrays.normals.append((normal_basis * normals[i]).normalized() if i < normals.size() else Vector3.UP)
				arrays.colors.append(color)
			if indices.is_empty():
				for i: int in range(vertices.size()):
					arrays.indices.append(base + i)
			else:
				for index: int in indices:
					arrays.indices.append(base + index)
	for child: Node in node.get_children():
		_append(child, transform, arrays, recolor, skip, false)


static func _color_of(visual: MeshInstance3D) -> Color:
	var source: Material = visual.material_override
	if source == null and visual.mesh.get_surface_count() > 0:
		source = visual.mesh.surface_get_material(0)
	if source is StandardMaterial3D:
		return (source as StandardMaterial3D).albedo_color
	return Color.WHITE
