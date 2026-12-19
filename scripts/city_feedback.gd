class_name CityFeedback
extends Node3D
## Disposable visuals. No currency, population or progression changes here.

var _coverage := Node3D.new()
var _effects := Node3D.new()
var _coverage_key: String = ""
var _tweens: Array[Tween] = []
var reduced_motion: bool = false
var _animation_active: bool = false
var _home_hint := HUDTheme.label("", 19, Color.WHITE)
var _home_position: Vector3


func _ready() -> void:
	add_child(_coverage)
	add_child(_effects)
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


func clear_effects() -> void:
	explain_home(Vector3.ZERO, "")
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	for child: Node in _effects.get_children():
		child.queue_free()
	_coverage_key = ""
	_coverage.hide()


func placed(cell: Vector2i) -> void:
	_pulse(Vector3(cell.x, 0.12, cell.y), Color("f5d279"), 0.75)


func arrivals(homes: Array[Vector2i]) -> void:
	for i: int in range(mini(8, homes.size())):
		_pulse(Vector3(homes[i].x, 0.15, homes[i].y), Color("a9e8bd"), 1.1)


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
			box.position = Vector3(point.x, 0.085, point.y)
			box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_coverage.add_child(box)


func _pulse(position_value: Vector3, color: Color, duration: float) -> void:
	if reduced_motion:
		return
	# Remove finished tweens; keep live effects bounded during fast construction.
	for i: int in range(_tweens.size() - 1, -1, -1):
		if not _tweens[i].is_valid():
			_tweens.remove_at(i)
	if _tweens.size() >= 16:
		return
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.42
	mesh.outer_radius = 0.48
	mesh.rings = 16
	mesh.ring_segments = 8
	ring.mesh = mesh
	ring.position = position_value
	ring.scale = Vector3(0.65, 0.1, 0.65)
	var material: StandardMaterial3D = _material(color)
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_effects.add_child(ring)
	var tween: Tween = create_tween().set_parallel(true)
	_tweens.append(tween)
	tween.tween_property(ring, "scale", Vector3(1.7, 0.1, 1.7), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(ring.queue_free)
	if not _animation_active:
		tween.pause()


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = false
	return material
