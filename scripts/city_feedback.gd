class_name CityFeedback
extends Node3D
## Disposable visuals and haptics. No currency, population or progression changes here.
## Placing pops the new building with a springy squash-and-stretch and a dust
## puff, selling shrinks it away, upgrades sparkle and first arrivals get confetti.
## Effects are bounded (MAX_EFFECTS live tweens), pause with the city and are
## skipped entirely with reduced motion.

const MAX_EFFECTS: int = 16
const POP_SECONDS: float = 0.42
const DUST := Color("efe3c8")
const CONFETTI: Array[Color] = [Color("c8553d"), Color("edc76a"), Color("8fd3c1"), Color("f0a8a0"), Color("fffcf4"), Color("2f8a57")]

## Shared with the camera so it can drop inertia without reaching into the HUD.
static var motion_reduced: bool = false
static var _shared: Dictionary = {}

var gridmap: GridMap
## Draws the cells on the land; effects stand at its heights and hide what they replace.
var structures_view: CityStructuresView
var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		motion_reduced = value
var _coverage := Node3D.new()
var _effects := Node3D.new()
var _coverage_key: String = ""
var _tweens: Array[Tween] = []
var _animation_active: bool = false
var _home_hint := HUDTheme.label("", 19, Color.WHITE)
var _home_position: Vector3


func _ready() -> void:
	add_child(_coverage)
	add_child(_effects)
	if gridmap == null and get_parent() != null and "gridmap" in get_parent():
		gridmap = get_parent().gridmap
	if structures_view == null and get_parent() != null and "structures_view" in get_parent():
		structures_view = get_parent().structures_view
	_home_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_hint.add_theme_stylebox_override("normal", HUDTheme.panel(HUDTheme.INK, 12, 9, false))
	_home_hint.hide()
	add_child(_home_hint)
	set_process(false)


func explain_home(anchor: Vector3, message: String) -> void:
	_home_position = anchor
	if message != _home_hint.text:
		_home_hint.text = message
		_home_hint.reset_size()
	_sync_home_hint()


func _sync_home_hint() -> void:
	var enabled := _animation_active and not _home_hint.text.is_empty()
	set_process(enabled)
	if enabled:
		_process(0.0)
	else:
		_home_hint.hide()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(_home_position):
		_home_hint.hide()
		return
	var point := camera.unproject_position(_home_position)
	var screen := get_viewport().get_visible_rect()
	_home_hint.visible = screen.has_point(point)
	if _home_hint.visible:
		var x := clampf(point.x - _home_hint.size.x * 0.5, 8.0, screen.size.x - _home_hint.size.x - 8.0)
		_home_hint.position = Vector2(x, maxf(8.0, point.y - _home_hint.size.y - 12.0)).round()


func set_animation_active(enabled: bool) -> void:
	_animation_active = enabled
	_sync_home_hint()
	for tween: Tween in _tweens:
		if tween.is_valid():
			if enabled:
				tween.play()
			else:
				tween.pause()
	for child: Node in _effects.get_children():
		if child is CPUParticles3D:
			(child as CPUParticles3D).speed_scale = 1.0 if enabled else 0.0


func clear_effects() -> void:
	explain_home(Vector3.ZERO, "")
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	for child: Node in _effects.get_children():
		child.queue_free()
	if structures_view != null:
		structures_view.clear_hidden()
	_coverage_key = ""
	_coverage.hide()


func placed(cell: Vector2i) -> void:
	haptic(14)
	if reduced_motion:
		return
	_pop(cell)
	_dust(cell, 14, 0.52)


func upgraded(cell: Vector2i) -> void:
	haptic(20)
	if reduced_motion:
		return
	_pop(cell)
	_dust(cell, 8, 0.45)
	_sparkle(cell)


## Call while the structure is still on the map, just before it is removed.
func demolishing(cell: Vector3i) -> void:
	haptic(22)
	if reduced_motion or gridmap == null:
		return
	var item: int = gridmap.get_cell_item(cell)
	if item < 0:
		return
	var proxy: MeshInstance3D = _proxy(item, gridmap.get_cell_item_basis(cell), Vector2i(cell.x, cell.z))
	var tween: Tween = _new_tween()
	if tween == null:
		proxy.queue_free()
		return
	tween.tween_method(_shrink.bind(proxy, proxy.basis), 0.0, 1.0, 0.3)
	tween.tween_callback(proxy.queue_free)
	_dust(Vector2i(cell.x, cell.z), 16, 0.55)


func arrivals(homes: Array[Vector2i]) -> void:
	for i: int in range(mini(6, homes.size())):
		_confetti(homes[i])


func show_coverage(cell: Vector2i, homes: Array[Vector2i], enabled: bool) -> void:
	_coverage.visible = enabled
	if not enabled:
		return
	var key: String = "%s:%s" % [cell, homes]
	if key == _coverage_key:
		return
	_coverage_key = key
	for child: Node in _coverage.get_children():
		_coverage.remove_child(child)
		child.queue_free()
	# The rule uses Manhattan distance, so preview the same diamond of tiles.
	for x: int in range(-CityEconomy.PARK_RADIUS, CityEconomy.PARK_RADIUS + 1):
		for z: int in range(-CityEconomy.PARK_RADIUS, CityEconomy.PARK_RADIUS + 1):
			var point: Vector2i = cell + Vector2i(x, z)
			if not CityEconomy.park_covers(cell, point) or not BuildRules.contains(point):
				continue
			var box := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.94, 0.012, 0.94)
			box.mesh = mesh
			box.material_override = _material(Color(0.24, 0.72, 0.48, 0.48 if homes.has(point) else 0.14))
			box.transform = _ground_tile(point, 0.085)
			box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_coverage.add_child(box)


## Light tap on iPhone; other platforms (and the editor) have no haptics to drive.
static func haptic(duration_ms: int) -> void:
	if OS.get_name() == "iOS":
		Input.vibrate_handheld(duration_ms, 0.45)


func _pop(cell: Vector2i) -> void:
	if gridmap == null:
		return
	var key := Vector3i(cell.x, 0, cell.y)
	var item: int = gridmap.get_cell_item(key)
	if item < 0:
		return
	var proxy: MeshInstance3D = _proxy(item, gridmap.get_cell_item_basis(key), cell)
	var tween: Tween = _new_tween()
	if tween == null:
		proxy.queue_free()
		return
	# The real building hides while its copy springs, so the squash reads.
	if structures_view != null:
		structures_view.set_cell_hidden(cell, true)
	# A warm flash shell over the springing copy makes the new building read instantly.
	var flash := MeshInstance3D.new()
	flash.mesh = proxy.mesh
	var glow: StandardMaterial3D = _shared_flash().duplicate()
	flash.material_override = glow
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.scale = Vector3.ONE * 1.015
	proxy.add_child(flash)
	var base: Basis = proxy.basis
	_spring(0.0, proxy, base)
	tween.set_parallel(true)
	tween.tween_method(_spring.bind(proxy, base), 0.0, 1.0, POP_SECONDS)
	tween.tween_property(glow, "albedo_color:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(_land.bind(proxy, cell))


func _land(proxy: MeshInstance3D, cell: Vector2i) -> void:
	if structures_view != null:
		structures_view.set_cell_hidden(cell, false)
	proxy.queue_free()


## Same mesh and materials as the drawn cell, at its height on the land.
## Road tiles come bent to their slope, so they need no extra rotation.
func _proxy(item: int, basis: Basis, cell: Vector2i) -> MeshInstance3D:
	var proxy := MeshInstance3D.new()
	proxy.mesh = gridmap.mesh_library.get_item_mesh(item)
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var y: float = _ground(cell)
	if structures_view != null and structures_view.is_road(cell):
		var bent: Mesh = structures_view.cell_mesh(cell)
		if bent != null:
			proxy.mesh = bent
			basis = Basis()
	proxy.transform = Transform3D(basis, Vector3(cell.x, y, cell.y))
	_effects.add_child(proxy)
	return proxy


## Height of the ground (or the structure's pad) on a cell.
func _ground(cell: Vector2i) -> float:
	if structures_view == null or structures_view.terrain == null:
		return 0.0
	if not BuildRules.contains(cell):
		return 0.0
	return structures_view.cell_y(cell)


## A flat marker tile lying on the cell's ground, tilted with a slope or road.
func _ground_tile(cell: Vector2i, lift: float) -> Transform3D:
	if structures_view == null or structures_view.terrain == null or not BuildRules.contains(cell):
		return Transform3D(Basis(), Vector3(cell.x, lift, cell.y))
	var terrain: CityTerrain = structures_view.terrain
	var corners: PackedFloat32Array
	if structures_view.is_road(cell):
		corners = structures_view.corners(cell)
	elif gridmap != null and gridmap.get_cell_item(Vector3i(cell.x, 0, cell.y)) != -1:
		var pad: float = structures_view.cell_y(cell)
		corners = PackedFloat32Array([pad, pad, pad, pad])
	else:
		corners = terrain.cell_corners(cell)
		for k: int in range(4):
			corners[k] = maxf(corners[k], terrain.water_level)
	return CityGroundworks.tile_transform(cell, corners, Basis(), lift)


## Small anticipation swell, then a quick ease-in collapse into the dust.
static func _shrink(t: float, proxy: MeshInstance3D, base: Basis) -> void:
	var swell: float = 1.0 + 0.08 * sin(minf(1.0, t / 0.25) * PI)
	var size: float = maxf(0.01, swell * (1.0 - pow(clampf((t - 0.15) / 0.85, 0.0, 1.0), 2.2)))
	proxy.basis = base.scaled_local(Vector3(size * 1.04, size, size * 1.04))


## Punch-in then damped squash-and-stretch: lands oversized and tall (covering the
## real cell), squashes wide, settles. The drawn building hides meanwhile (only the
## drawing, never the saved cell); the copy still starts at or above full size.
static func _spring(t: float, proxy: MeshInstance3D, base: Basis) -> void:
	var height: float = 1.0 + 0.3 * exp(-4.5 * t) * cos(TAU * 1.4 * t)
	var width: float = 1.0 + 0.16 * exp(-6.0 * t) - 0.5 * (height - 1.0) * (1.0 - exp(-12.0 * t))
	proxy.basis = base.scaled_local(Vector3(width, height, width))


func _dust(cell: Vector2i, amount: int, radius: float) -> void:
	var particles: CPUParticles3D = _particles(amount, 0.8, _shared_mesh("puff"))
	if particles == null:
		return
	particles.position = Vector3(cell.x, _ground(cell) + 0.1, cell.y)
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	particles.emission_ring_axis = Vector3.UP
	particles.emission_ring_radius = radius
	particles.emission_ring_inner_radius = radius * 0.7
	particles.emission_ring_height = 0.02
	particles.direction = Vector3.UP
	particles.spread = 75.0
	particles.initial_velocity_min = 0.2
	particles.initial_velocity_max = 0.45
	particles.radial_accel_min = 0.5
	particles.radial_accel_max = 1.0
	particles.gravity = Vector3(0, -0.3, 0)
	particles.damping_min = 0.6
	particles.damping_max = 1.0
	particles.scale_amount_min = 0.7
	particles.scale_amount_max = 1.4
	particles.scale_amount_curve = _shared_curve("grow")
	particles.color = DUST
	particles.color_ramp = _shared_fade()
	_launch(particles)


func _sparkle(cell: Vector2i) -> void:
	var particles: CPUParticles3D = _particles(24, 1.1, _shared_mesh("star"))
	if particles == null:
		return
	var top: float = _top(cell)
	# A ring hugging the walls so the twinkles are not hidden inside the building.
	particles.position = Vector3(cell.x, _ground(cell) + top * 0.5, cell.y)
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	particles.emission_ring_axis = Vector3.UP
	particles.emission_ring_radius = 0.62
	particles.emission_ring_inner_radius = 0.5
	particles.emission_ring_height = top
	particles.direction = Vector3.UP
	particles.spread = 20.0
	particles.initial_velocity_min = 0.4
	particles.initial_velocity_max = 0.9
	particles.gravity = Vector3.ZERO
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.2
	particles.scale_amount_curve = _shared_curve("twinkle")
	particles.color = Color("ffcf4a")
	particles.color_ramp = _shared_fade()
	_launch(particles)


func _confetti(cell: Vector2i) -> void:
	var particles: CPUParticles3D = _particles(22, 1.3, _shared_mesh("spark"))
	if particles == null:
		return
	particles.position = Vector3(cell.x, _ground(cell) + _top(cell) + 0.05, cell.y)
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.15
	particles.direction = Vector3.UP
	particles.spread = 55.0
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 2.4
	particles.gravity = Vector3(0, -3.2, 0)
	particles.damping_min = 0.4
	particles.damping_max = 0.8
	particles.scale_amount_min = 0.7
	particles.scale_amount_max = 1.1
	particles.color_initial_ramp = _shared_confetti()
	particles.color_ramp = _shared_fade()
	_launch(particles)


## Roof height of whatever stands on the cell (flat tiles fall back to a small lift).
func _top(cell: Vector2i) -> float:
	if gridmap == null:
		return 0.6
	var item: int = gridmap.get_cell_item(Vector3i(cell.x, 0, cell.y))
	if item < 0:
		return 0.3
	return maxf(0.3, gridmap.mesh_library.get_item_mesh(item).get_aabb().end.y)


func _particles(amount: int, lifetime: float, mesh: Mesh) -> CPUParticles3D:
	if reduced_motion:
		return null
	var tween: Tween = _new_tween()
	if tween == null:
		return null
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.explosiveness = 0.9
	particles.amount = amount
	particles.lifetime = lifetime
	particles.mesh = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.speed_scale = 1.0 if _animation_active else 0.0
	# Stay hidden for the frame it spawns in: the particle buffer is only filled on
	# its first update, and drawing before that shows unlit placeholder quads.
	particles.visible = false
	tween.set_parallel(true)
	tween.tween_callback(particles.show).set_delay(0.02)
	tween.tween_callback(particles.queue_free).set_delay(lifetime + 0.15)
	return particles


func _launch(particles: CPUParticles3D) -> void:
	_effects.add_child(particles)
	particles.emitting = true


func _new_tween() -> Tween:
	# Remove finished tweens; keep live effects bounded during fast construction.
	for i: int in range(_tweens.size() - 1, -1, -1):
		if not _tweens[i].is_valid():
			_tweens.remove_at(i)
	if _tweens.size() >= MAX_EFFECTS:
		return null
	var tween: Tween = create_tween()
	_tweens.append(tween)
	if not _animation_active:
		tween.pause()
	return tween


static func _shared_mesh(kind: String) -> Mesh:
	if _shared.has(kind):
		return _shared[kind]
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh: PrimitiveMesh
	if kind == "puff":
		var sphere := SphereMesh.new()
		sphere.radius = 0.1
		sphere.height = 0.17
		sphere.radial_segments = 8
		sphere.rings = 4
		mesh = sphere
	else:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.3, 0.3) if kind == "star" else Vector2(0.1, 0.1)
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		# Keep scale so idle (zero-scale) particles stay invisible and size curves apply.
		material.billboard_keep_scale = true
		if kind == "star":
			material.albedo_texture = _star_texture()
		mesh = quad
	mesh.material = material
	_shared[kind] = mesh
	return mesh


## Four-point twinkle, generated once (32 px) instead of shipping an image.
static func _star_texture() -> Texture2D:
	var size: int = 32
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in range(size):
		for x: int in range(size):
			var point := Vector2((x + 0.5) / size - 0.5, (y + 0.5) / size - 0.5) * 2.0
			var rays: float = maxf(1.0 - absf(point.x) * 7.0 - absf(point.y) * 1.1, 1.0 - absf(point.y) * 7.0 - absf(point.x) * 1.1)
			var core: float = 1.0 - point.length() * 2.2
			image.set_pixel(x, y, Color(1, 1, 1, clampf(maxf(rays, core), 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


static func _shared_flash() -> StandardMaterial3D:
	if _shared.has("flash"):
		return _shared["flash"]
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.97, 0.86, 0.7)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared["flash"] = material
	return material


static func _shared_curve(kind: String) -> Curve:
	if _shared.has(kind):
		return _shared[kind]
	var curve := Curve.new()
	if kind == "grow":
		curve.add_point(Vector2(0.0, 0.45))
		curve.add_point(Vector2(0.3, 1.0))
		curve.add_point(Vector2(1.0, 1.25))
	else:
		curve.add_point(Vector2(0.0, 0.0))
		curve.add_point(Vector2(0.2, 1.0))
		curve.add_point(Vector2(1.0, 0.0))
	_shared[kind] = curve
	return curve


static func _shared_fade() -> Gradient:
	if _shared.has("fade"):
		return _shared["fade"]
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.95))
	gradient.set_color(1, Color(1, 1, 1, 0.0))
	gradient.add_point(0.6, Color(1, 1, 1, 0.75))
	_shared["fade"] = gradient
	return gradient


static func _shared_confetti() -> Gradient:
	if _shared.has("confetti"):
		return _shared["confetti"]
	var gradient := Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var colors := PackedColorArray(CONFETTI)
	var offsets := PackedFloat32Array()
	for i: int in range(CONFETTI.size()):
		offsets.append(float(i) / CONFETTI.size())
	gradient.offsets = offsets
	gradient.colors = colors
	_shared["confetti"] = gradient
	return gradient


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = false
	return material
