class_name CityAmbient
extends Node3D
## Cheap ambient motion that never touches the city: a small flock of swallows
## (one MultiMesh draw) and a few slow cloud shadows (decals; Mobile/Forward+ only,
## the Compatibility renderer simply skips them). Advanced by CityLife, so it
## pauses with the city and stays still with reduced motion. Over sculpted hills the
## cloud decals are tall enough to reach the highest land and swallows climb to
## keep a clear gap above the ground below them.

const BIRDS: int = 5
const CLOUDS: int = 3
const DRIFT := Vector3(0.21, 0.0, 0.11)
const CLOUD_SIZES: Array[Vector3] = [Vector3(9.0, 10.0, 6.0), Vector3(7.0, 10.0, 4.6), Vector3(10.0, 10.0, 6.5)]
## Cloud decals project straight down through [y - 11, y + 11]: below the deepest lake
## bed and above the highest hill (CityTerrain.MIN_HEIGHT / MAX_HEIGHT).
const CLOUD_SIZES_Y: float = 22.0
const CLOUD_Y: float = 3.5
const CLOUD_STARTS: Array[Vector3] = [Vector3(-9.0, CLOUD_Y, -4.0), Vector3(5.0, CLOUD_Y, 7.0), Vector3(-2.0, CLOUD_Y, 15.0)]
## Swallows keep at least this much air above the land under them.
const BIRD_CLEARANCE: float = 1.6
const WRAP: float = 24.0

var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if is_node_ready():
			_birds.visible = not value
var _birds := MultiMeshInstance3D.new()
var _clouds: Array[Decal] = []
var _time: float = 0.0
var _centre := Vector3.ZERO
var _radius: float = 5.0
## Sculpted land; null means the old flat ground.
var terrain: CityTerrain
## Per-bird lift over hills, eased so a flock glides up a slope instead of jumping.
var _lift := PackedFloat32Array()


func _ready() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _bird_mesh()
	multimesh.instance_count = BIRDS
	_birds.multimesh = multimesh
	_birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_birds.visible = not reduced_motion
	add_child(_birds)
	var texture: Texture2D = _cloud_texture()
	for i: int in range(CLOUDS):
		var cloud := Decal.new()
		cloud.texture_albedo = texture
		cloud.modulate = Color(0.16, 0.2, 0.34, 0.45)
		cloud.normal_fade = 0.35
		cloud.size = Vector3(CLOUD_SIZES[i].x, CLOUD_SIZES_Y, CLOUD_SIZES[i].z)
		cloud.position = CLOUD_STARTS[i]
		cloud.upper_fade = 0.05
		cloud.lower_fade = 0.05
		add_child(cloud)
		_clouds.append(cloud)
	_update_birds()


## Birds circle the built-up part of town; called on rebuild, not per frame.
func set_area(centre: Vector3, radius: float) -> void:
	_centre = centre
	_radius = clampf(radius, 3.0, 6.0)
	if is_node_ready() and not reduced_motion:
		_update_birds()


func advance(delta: float) -> void:
	if reduced_motion:
		return
	_time += delta
	_update_birds(delta)
	for cloud: Decal in _clouds:
		var point: Vector3 = cloud.position + DRIFT * delta
		if point.x > WRAP or point.z > WRAP:
			point -= DRIFT.normalized() * WRAP * 2.0
		cloud.position = point


func _update_birds(delta: float = -1.0) -> void:
	var multimesh: MultiMesh = _birds.multimesh
	if _lift.size() != BIRDS:
		_lift.resize(BIRDS)
		_lift.fill(0.0)
	for i: int in range(BIRDS):
		var angle: float = _time * 0.32 + i * 0.42
		var radius: float = _radius * (0.82 + 0.06 * i)
		var height: float = 2.6 + 0.18 * i + sin(_time * 0.9 + i) * 0.12
		var point := _centre + Vector3(cos(angle) * radius, height, sin(angle) * radius)
		if terrain != null:
			# Look a little ahead along the circle too, so the flock rises before a ridge.
			var ahead: float = angle + 0.35
			var land: float = maxf(terrain.height_at(point.x, point.z), terrain.height_at(_centre.x + cos(ahead) * radius, _centre.z + sin(ahead) * radius))
			var need: float = maxf(land + BIRD_CLEARANCE - point.y, 0.0)
			# Settled placement (no delta) snaps; flight eases at about 1.5 m/s.
			_lift[i] = need if delta < 0.0 else move_toward(_lift[i], need, maxf(delta, 0.0) * 1.5)
			point.y += maxf(_lift[i], land + 0.9 - point.y)
		# Counter-clockwise tangent; slight inward bank and a quick wing beat.
		var heading: float = atan2(-sin(angle), cos(angle))
		var flap: float = sin(_time * 10.0 + i * 1.7)
		var basis := Basis(Vector3.UP, heading) * Basis(Vector3.BACK, -0.28) * Basis.from_scale(Vector3(1.0, flap, 1.0))
		multimesh.set_instance_transform(i, Transform3D(basis, point))


## Soft lumpy blob (three overlapping falloffs) baked once into a small texture.
static func _cloud_texture() -> Texture2D:
	var size: int = 64
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var lobes: Array[Vector3] = [Vector3(0.36, 0.52, 0.34), Vector3(0.62, 0.46, 0.36), Vector3(0.5, 0.56, 0.4)]
	for y: int in range(size):
		for x: int in range(size):
			var point := Vector2((x + 0.5) / size, (y + 0.5) / size)
			var alpha: float = 0.0
			for lobe: Vector3 in lobes:
				var falloff: float = clampf(1.0 - point.distance_to(Vector2(lobe.x, lobe.y)) / lobe.z, 0.0, 1.0)
				alpha = maxf(alpha, smoothstep(0.0, 0.75, falloff))
			image.set_pixel(x, y, Color(1, 1, 1, alpha))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _bird_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color("343a48"))
	var nose := Vector3(0, 0, 0.05)
	var tail := Vector3(0, 0, -0.05)
	for side: float in [-1.0, 1.0]:
		tool.set_normal(Vector3.UP)
		tool.add_vertex(nose)
		tool.add_vertex(Vector3(side * 0.12, 0.035, -0.03))
		tool.add_vertex(Vector3(0, 0, -0.02))
		tool.add_vertex(Vector3(0, 0, -0.02))
		tool.add_vertex(Vector3(side * 0.035, 0.0, -0.085))
		tool.add_vertex(tail)
	var mesh: ArrayMesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)
	return mesh
