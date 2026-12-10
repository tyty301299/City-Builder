class_name CityMeshBaker
extends RefCounted
## Flatten all mesh parts and local transforms for GridMap's single-mesh items.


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
				tool.set_material(material)
				tool.commit(result)
	for child: Node in node.get_children():
		_append(child, transform, result)
