extends TextureRect
## Static model thumbnails: isolated worlds, rendered once, no per-frame rebuilds.

var _viewport: SubViewport


func setup(scene: PackedScene, hero_catalog: Array[Structure] = []) -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(640, 520) if not hero_catalog.is_empty() else Vector2i(192, 144)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	var world := Node3D.new()
	_viewport.add_child(world)
	if hero_catalog.is_empty():
		world.add_child(scene.instantiate())
	else:
		var indices: Array[int] = [7, 8, 9, 10, 13, 6, 0]
		var positions: Array[Vector3] = [Vector3(-1, 0, -1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(0, 0, 1), Vector3.ZERO]
		for i: int in range(indices.size()):
			var model := hero_catalog[indices[i]].model.instantiate() as Node3D
			world.add_child(model)
			model.position = positions[i]
		var floor_mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(3.5, 0.14, 3.5)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("b8d4b4")
		box.material = material
		floor_mesh.mesh = box
		floor_mesh.position = Vector3(0, -0.12, 0)
		world.add_child(floor_mesh)
	var bounds := AABB()
	var first: bool = true
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var transformed: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = transformed if first else bounds.merge(transformed)
		first = false
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0, 0, 0, 0)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.7
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 1.2
	world.add_child(sun)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var radius: float = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	camera.size = maxf(1.5, radius * 1.48)
	camera.look_at_from_position(bounds.get_center() + Vector3(4, 3, 5), bounds.get_center())
	texture = _viewport.get_texture()
