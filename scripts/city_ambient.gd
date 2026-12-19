class_name CityAmbient
extends Node3D
## Cheap ambient motion that never touches the city: a small flock of birds (one
## MultiMesh draw; white seagulls wheeling over the lake when the land has one, small
## dark birds over the town otherwise), a few slow cloud shadows (decals; Mobile/
## Forward+ only, the Compatibility renderer simply skips them) and, on warm nights,
## fireflies over the meadow. Advanced by CityLife, so it pauses with the city and
## stays still with reduced motion. CityDaylight tells it the time and weather: more
## and darker cloud shadows when it is cloudy, none in the rain or at night, birds
## roosting after dark and in the rain. Over sculpted hills the cloud decals are tall
## enough to reach the highest land and birds climb to keep a clear gap above it.

const BIRDS: int = 5
const CLOUDS: int = 5
const FIREFLIES: int = 18
const DRIFT := Vector3(0.21, 0.0, 0.11)
const CLOUD_SIZES: Array[Vector3] = [Vector3(9.0, 10.0, 6.0), Vector3(7.0, 10.0, 4.6), Vector3(10.0, 10.0, 6.5), Vector3(12.0, 10.0, 7.5), Vector3(8.5, 10.0, 6.0)]
## Cloud decals project straight down through [y - 11, y + 11]: below the deepest lake
## bed and above the highest hill (CityTerrain.MIN_HEIGHT / MAX_HEIGHT).
const CLOUD_SIZES_Y: float = 22.0
const CLOUD_Y: float = 3.5
const CLOUD_STARTS: Array[Vector3] = [Vector3(-9.0, CLOUD_Y, -4.0), Vector3(5.0, CLOUD_Y, 7.0), Vector3(-2.0, CLOUD_Y, 15.0), Vector3(12.0, CLOUD_Y, -10.0), Vector3(-16.0, CLOUD_Y, 10.0)]
## Clear skies show the first three, lighter; cloudy skies all five, darker.
const CLEAR_CLOUDS: int = 3
## Birds keep at least this much air above the land under them.
const BIRD_CLEARANCE: float = 1.6
const WRAP: float = 24.0

var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if is_node_ready():
			_sync_visibility()
var _birds := MultiMeshInstance3D.new()
var _clouds: Array[Decal] = []
var _fireflies := MultiMeshInstance3D.new()
var _time: float = 0.0
var _centre := Vector3.ZERO
var _radius: float = 5.0
## Sculpted land; null means the old flat ground.
var terrain: CityTerrain:
	set(value):
		terrain = value
		_lake_dirty = true
## Per-bird lift over hills, eased so a flock glides up a slope instead of jumping.
var _lift := PackedFloat32Array()
## Gulls over the lake (true) or small birds over the town. One mesh for both: the
## instance colour turns the white gull dark, so switching never compiles anything.
var seagulls: bool = false
var _lake: Variant = null
var _lake_dirty: bool = true
var _night: float = 0.0
var _cloud: float = 0.0
var _rain: float = 0.0
var _firefly_home := PackedVector3Array()


func _ready() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _bird_mesh(Color("f6f6f2"), Color("9aa3ad"))
	multimesh.instance_count = BIRDS
	for i: int in range(BIRDS):
		multimesh.set_instance_color(i, Color(0.2, 0.22, 0.27))
	_birds.name = "Birds"
	_birds.multimesh = multimesh
	_birds.material_override = CityScenery._world().material
	_birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	var flies := MultiMesh.new()
	flies.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	flies.mesh = quad
	flies.instance_count = FIREFLIES
	_fireflies.name = "Fireflies"
	_fireflies.multimesh = flies
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://sprites/lamp_glow.gdshader")
	glow.set_shader_parameter("warm", Color(0.78, 1.0, 0.45))
	glow.set_shader_parameter("strength", 0.9)
	_fireflies.material_override = glow
	_fireflies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fireflies.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 12, 40))
	add_child(_fireflies)
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	for i: int in range(FIREFLIES):
		# Along the meadow round the edge of the land, where the grass is long.
		var along: float = rng.randf_range(-15.0, 15.0)
		var out: float = rng.randf_range(12.5, 15.5) * (1.0 if rng.randf() < 0.5 else -1.0)
		_firefly_home.append(Vector3(along, rng.randf_range(0.3, 0.8), out) if i % 2 == 0 else Vector3(out, rng.randf_range(0.3, 0.8), along))
	_update_birds()
	_update_fireflies()
	_sync_visibility()


## Birds circle the built-up part of town, or the lake when there is one; called on
## rebuild, not per frame.
func set_area(centre: Vector3, radius: float) -> void:
	_centre = centre
	_radius = clampf(radius, 3.0, 6.0)
	if _lake_dirty:
		_lake_dirty = false
		_lake = _lake_centre()
	seagulls = _lake != null
	if seagulls:
		_centre = _lake
		_radius = 3.6
	if is_node_ready():
		var tint := Color.WHITE if seagulls else Color(0.2, 0.22, 0.27)
		for i: int in range(BIRDS):
			_birds.multimesh.set_instance_color(i, tint)
		if not reduced_motion:
			_update_birds()


func _on_terrain_changed(_rect: Rect2i) -> void:
	_lake_dirty = true


## Middle of the land's water, or null when it has none: one height sample per metre,
## read straight from the height grid. Only re-run after the land changes.
func _lake_centre() -> Variant:
	if terrain == null:
		return null
	if not terrain.changed.is_connected(_on_terrain_changed):
		terrain.changed.connect(_on_terrain_changed)
	var sum := Vector2.ZERO
	var count: int = 0
	var level: float = terrain.water_level
	for j: int in range(0, CityTerrain.SIDE, CityTerrain.RES):
		for i: int in range(0, CityTerrain.SIDE, CityTerrain.RES):
			if terrain.sample(i, j) < level:
				sum += Vector2(i, j)
				count += 1
	if count < 4:
		return null
	var middle: Vector2 = CityTerrain.ORIGIN + sum / float(count) / float(CityTerrain.RES)
	return Vector3(middle.x, 0.0, middle.y)


## From CityDaylight: how dark (0..1), how overcast (0..1) and how wet (0..1) it is.
func set_daylight(night: float, cloud: float, rain: float) -> void:
	if absf(night - _night) < 0.01 and absf(cloud - _cloud) < 0.01 and absf(rain - _rain) < 0.01:
		return
	_night = night
	_cloud = cloud
	_rain = rain
	if is_node_ready():
		_sync_visibility()


func _sync_visibility() -> void:
	_birds.visible = not reduced_motion and _night < 0.5 and _rain < 0.5
	# Shadows need sunshine: fewer and fainter by dusk, none at night or in the rain.
	var sun: float = (1.0 - smoothstep(0.2, 0.6, _night)) * (1.0 - smoothstep(0.6, 0.9, _cloud)) * (1.0 - _rain)
	var shown: int = CLEAR_CLOUDS if _cloud < 0.3 else CLOUDS
	var darkness: float = lerpf(0.4, 0.55, clampf(_cloud / 0.6, 0.0, 1.0)) * sun
	for i: int in range(_clouds.size()):
		var cloud: Decal = _clouds[i]
		cloud.visible = i < shown and darkness > 0.02
		cloud.modulate.a = darkness
	_fireflies.visible = _night > 0.6 and _rain < 0.2


func advance(delta: float) -> void:
	if reduced_motion:
		return
	_time += delta
	_update_birds(delta)
	if _fireflies.visible:
		_update_fireflies()
	var drift: Vector3 = DRIFT * (1.0 + 0.8 * _cloud)
	for cloud: Decal in _clouds:
		var point: Vector3 = cloud.position + drift * delta
		if point.x > WRAP or point.z > WRAP:
			point -= DRIFT.normalized() * WRAP * 2.0
		cloud.position = point


func _update_birds(delta: float = -1.0) -> void:
	var multimesh: MultiMesh = _birds.multimesh
	if _lift.size() != BIRDS:
		_lift.resize(BIRDS)
		_lift.fill(0.0)
	for i: int in range(BIRDS):
		# Gulls glide in wider, slower arcs; small birds flit.
		var angle: float = _time * (0.22 if seagulls else 0.32) + i * 0.42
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
		# Counter-clockwise tangent; slight inward bank and a wing beat (gulls mostly glide).
		var heading: float = atan2(-sin(angle), cos(angle))
		var flap: float = sin(_time * (4.0 if seagulls else 10.0) + i * 1.7)
		if seagulls:
			flap = 0.55 + 0.45 * flap
		var size: float = 1.6 if seagulls else 1.0
		var basis := Basis(Vector3.UP, heading) * Basis(Vector3.BACK, -0.28) * Basis.from_scale(Vector3(size, flap * size, size))
		multimesh.set_instance_transform(i, Transform3D(basis, point))


func _update_fireflies() -> void:
	var multimesh: MultiMesh = _fireflies.multimesh
	for i: int in range(FIREFLIES):
		var home: Vector3 = _firefly_home[i]
		var wander := Vector3(sin(_time * 0.7 + i * 2.1) * 0.35, sin(_time * 1.1 + i) * 0.12, cos(_time * 0.6 + i * 1.3) * 0.35)
		var ground: float = terrain.height_at(home.x, home.z) if terrain != null else 0.0
		var point: Vector3 = home + wander + Vector3(0.0, ground, 0.0)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.09), point))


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


## A bird as two thin wing triangles each way up, in the countryside's own scenery
## material (already compiled for the MultiMesh scenery, so a flock coming into view
## never stalls on a shader). Fully tintable: white gulls, or dark birds by instance colour.
static func _bird_mesh(body: Color, tips: Color) -> ArrayMesh:
	var m := SceneryMesh.new()
	var nose := Vector3(0, 0, 0.05)
	var tail := Vector3(0, 0, -0.05)
	var root := Vector3(0, 0, -0.02)
	for side: float in [-1.0, 1.0]:
		var tip := Vector3(side * 0.12, 0.035, -0.03)
		for facing: float in [1.0, -1.0]:
			m.pivot(Vector3(side * 0.04, -0.2 * facing, 0.0))
			m.triangle(nose, tip, root, tips, 1.0)
			m.triangle(root, Vector3(side * 0.035, 0.0, -0.085), tail, body, 1.0)
	return m.commit()
