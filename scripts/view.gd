extends Node3D

signal world_tapped(position: Vector2)
signal framing_requested
signal road_started(position: Vector2)
signal road_updated(position: Vector2)
signal road_canceled

const SPEED: float = 12.0
const PAN_LIMIT: float = 18.0
const MIN_ZOOM: float = 22.0
const MAX_ZOOM: float = 160.0
## Pan feel: how far the map can be pulled past its edge, how fast a flick glides to rest,
## and the double-tap zoom step. Reduced motion turns off glide and rubber banding.
const RUBBER: float = 2.2
const GLIDE_DECAY: float = 4.2
const MAX_GLIDE: float = 32.0
const FLICK_WINDOW_USEC: int = 90000
const DOUBLE_TAP_MSEC: int = 320
const DOUBLE_TAP_DISTANCE: float = 44.0
const DOUBLE_TAP_ZOOM: float = 0.68
var camera_position: Vector3 = Vector3.ZERO
var camera_rotation: Vector3 = Vector3.ZERO
var zoom: float = 42.0
var gesture := MapGesture.new()
var input_enabled: bool = true
var road_drawing: bool = false
## Double-tap zoom only in plain view mode; build tools use quick taps to pick cells.
var plain_view: bool = true
var _drawing_pointer: int = -2
var _touches_down: Dictionary = {}
var _glide := Vector3.ZERO
var _overscroll := Vector3.ZERO
var _pan_velocity := Vector3.ZERO
var _last_pan_usec: int = 0
var _last_tap_msec: int = -100000
var _last_tap_position := Vector2.ZERO
@onready var camera: Camera3D = $Camera


func _ready() -> void:
	camera_position = position
	camera_rotation = rotation_degrees
	camera.position.z = zoom


func _process(delta: float) -> void:
	if input_enabled:
		var direction := Input.get_vector("camera_left", "camera_right", "camera_forward", "camera_back")
		camera_position += Vector3(direction.x, 0.0, direction.y).rotated(Vector3.UP, rotation.y) * SPEED * delta
		_clamp_pan()
		if _glide != Vector3.ZERO and gesture.points.is_empty():
			_advance_glide(delta)
	if _overscroll != Vector3.ZERO and gesture.points.is_empty():
		# Spring back from past the edge once the finger lets go.
		_overscroll *= exp(-9.0 * delta)
		if _overscroll.length_squared() < 0.0001:
			_overscroll = Vector3.ZERO
	var weight: float = 1.0 - exp(-10.0 * delta)
	position = position.lerp(camera_position + _soft(_overscroll), weight)
	rotation_degrees = rotation_degrees.lerp(camera_rotation, weight)
	camera.position = camera.position.lerp(Vector3(0, 0, zoom), 1.0 - exp(-8.0 * delta))


func _advance_glide(delta: float) -> void:
	var raw: Vector3 = camera_position + _glide * delta
	camera_position = raw
	_clamp_pan()
	var excess: Vector3 = raw - camera_position
	# Hitting the edge turns the remaining glide into a small rubber-band bounce.
	if excess.x != 0.0:
		_overscroll.x += excess.x * 4.0
		_glide.x = 0.0
	if excess.z != 0.0:
		_overscroll.z += excess.z * 4.0
		_glide.z = 0.0
	_glide *= exp(-GLIDE_DECAY * delta)
	if _glide.length_squared() < 0.01:
		_glide = Vector3.ZERO


## Diminishing pull past the pan limit (never more than RUBBER world units).
static func _soft(overscroll: Vector3) -> Vector3:
	return Vector3(signf(overscroll.x) * RUBBER * (1.0 - exp(-absf(overscroll.x) / RUBBER)), 0.0,
		signf(overscroll.z) * RUBBER * (1.0 - exp(-absf(overscroll.z) / RUBBER)))


func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches_down[event.index] = true
			if _touches_down.size() > 1:
				_mark_multiple_touches()
				if _drawing_pointer != -2:
					_drawing_pointer = -2
					road_canceled.emit()
		else:
			_touches_down.erase(event.index)
	# Clear accepted pointers even if UI consumes the release. Defer until after
	# _unhandled_input, so a normal world tap can still finish its gesture.
	if event is InputEventScreenTouch and not event.pressed:
		call_deferred("_discard_released", event.index, gesture.points.get(event.index))
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		call_deferred("_discard_released", -1, gesture.points.get(-1))


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			_discard_pointer(event.index)
		elif event.pressed:
			_press_pointer(event.index, event.position)
		else:
			_release_pointer(event.index, event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_drag_pointer(event.index, event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press_pointer(-1, event.position)
			else:
				_release_pointer(-1, event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom(zoom - 3.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom(zoom + 3.0)
	elif event is InputEventMouseMotion:
		if Input.is_action_pressed("camera_rotate"):
			camera_rotation.y -= event.relative.x * 0.2
		else:
			_drag_pointer(-1, event.position)
	elif event.is_action_pressed("camera_center"):
		framing_requested.emit()


func set_zoom(value: float) -> void:
	zoom = clampf(value, MIN_ZOOM, MAX_ZOOM)


func rotate_camera() -> void:
	camera_rotation.y += 90.0


func center_camera() -> void:
	stop_motion()
	camera_position = Vector3.ZERO


## Drop any glide or edge pull, e.g. when code moves the camera on purpose.
func stop_motion() -> void:
	_glide = Vector3.ZERO
	_overscroll = Vector3.ZERO
	_pan_velocity = Vector3.ZERO


func frame_cells(cells: Array[Vector3i], immediate: bool = false) -> void:
	if cells.is_empty():
		center_camera()
		return
	stop_motion()
	var bounds := AABB(Vector3(cells[0]) - Vector3(0.75, 0, 0.75), Vector3(1.5, 3.0, 1.5))
	for cell: Vector3i in cells:
		bounds = bounds.merge(AABB(Vector3(cell) - Vector3(0.75, 0, 0.75), Vector3(1.5, 3.0, 1.5)))
	camera_position = Vector3(bounds.get_center().x, 0.75, bounds.get_center().z)
	_clamp_pan()
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = viewport_size.x / maxf(viewport_size.y, 1.0)
	var tangent: float = tan(deg_to_rad(camera.fov) * 0.5)
	var inverse_rotation: Basis = Basis.from_euler(camera_rotation * PI / 180.0).inverse()
	var distance: float = MIN_ZOOM
	# Fit occupied cells, rather than empty corners of their enclosing rectangle.
	for cell: Vector3i in cells:
		var tile := AABB(Vector3(cell) - Vector3(0.6, 0, 0.6), Vector3(1.2, 3.0, 1.2))
		for i: int in range(8):
			var corner: Vector3 = inverse_rotation * (tile.get_endpoint(i) - camera_position)
			distance = maxf(distance, corner.z + maxf(absf(corner.y) / tangent, absf(corner.x) / (tangent * aspect)) / 0.78)
	set_zoom(distance)
	if immediate:
		position = camera_position
		rotation_degrees = camera_rotation
		camera.position = Vector3(0, 0, zoom)


func _clamp_pan() -> void:
	camera_position.x = clampf(camera_position.x, -PAN_LIMIT, PAN_LIMIT)
	camera_position.z = clampf(camera_position.z, -PAN_LIMIT, PAN_LIMIT)


func focus_cell(cell: Vector2i, immediate: bool = false) -> void:
	stop_motion()
	camera_position = Vector3(cell.x, 0.0, cell.y)
	if immediate:
		position = camera_position


func _apply_gesture(change: Dictionary) -> void:
	if change.has("from"):
		var plane := Plane(Vector3.UP, 0.0)
		var before: Variant = plane.intersects_ray(camera.project_ray_origin(change["from"]), camera.project_ray_normal(change["from"]))
		# Project the new midpoint at the new zoom so the ground stays under the fingers.
		if change.has("zoom"):
			set_zoom(zoom * float(change["zoom"]))
			camera.position.z = zoom
		var after: Variant = plane.intersects_ray(camera.project_ray_origin(change["to"]), camera.project_ray_normal(change["to"]))
		if before != null and after != null:
			var shift: Vector3 = before - after
			var raw: Vector3 = position - _soft(_overscroll) + _overscroll + shift
			camera_position = raw
			_clamp_pan()
			# Past the edge the map follows the finger with growing resistance.
			_overscroll = Vector3.ZERO if CityFeedback.motion_reduced else raw - camera_position
			position = camera_position + _soft(_overscroll)
			if not change.has("zoom"):
				_track_velocity(shift)


func _track_velocity(shift: Vector3) -> void:
	var now: int = Time.get_ticks_usec()
	var elapsed: float = (now - _last_pan_usec) / 1000000.0
	_last_pan_usec = now
	if elapsed <= 0.0 or elapsed > 0.1:
		_pan_velocity = Vector3.ZERO
		return
	_pan_velocity = _pan_velocity.lerp(shift / maxf(elapsed, 0.008), 0.5)


## Zoom one step in toward a double-tapped point, keeping that point under the finger.
func zoom_step_at(screen_position: Vector2) -> void:
	var ground: Variant = Plane(Vector3.UP, 0.0).intersects_ray(camera.project_ray_origin(screen_position), camera.project_ray_normal(screen_position))
	var previous: float = zoom
	set_zoom(zoom * DOUBLE_TAP_ZOOM)
	if ground != null and previous > 0.0:
		var point: Vector3 = ground
		camera_position = Vector3(point.x, camera_position.y, point.z) + (camera_position - Vector3(point.x, camera_position.y, point.z)) * (zoom / previous)
		_clamp_pan()
	stop_motion()
	if CityFeedback.motion_reduced:
		position = camera_position
		camera.position = Vector3(0, 0, zoom)


func _discard_released(id: int, old_point: Variant) -> void:
	# iOS may reuse an index before the deferred cleanup runs.
	if old_point != null and is_same(gesture.points.get(id), old_point):
		_discard_pointer(id)


func _discard_pointer(id: int) -> void:
	_touches_down.erase(id)
	if _drawing_pointer == id:
		_drawing_pointer = -2
		road_canceled.emit()
	gesture.points.erase(id)


func _press_pointer(id: int, screen_position: Vector2) -> void:
	# Touching the map catches a gliding camera.
	_glide = Vector3.ZERO
	_pan_velocity = Vector3.ZERO
	gesture.press(id, screen_position)
	if _touches_down.size() > 1:
		_mark_multiple_touches()
	if not road_drawing:
		return
	if _touches_down.size() > gesture.points.size():
		_drawing_pointer = -2
		road_canceled.emit()
		return
	if gesture.points.size() == 1:
		_drawing_pointer = id
		road_started.emit(screen_position)
	else:
		_drawing_pointer = -2
		road_canceled.emit()


func _drag_pointer(id: int, screen_position: Vector2) -> void:
	var change: Dictionary = gesture.drag(id, screen_position)
	if _touches_down.size() > 1 and _touches_down.size() > gesture.points.size():
		return
	if road_drawing and _drawing_pointer == id:
		road_updated.emit(screen_position)
	elif not road_drawing or change.has("zoom"):
		_apply_gesture(change)


func _release_pointer(id: int, screen_position: Vector2) -> void:
	var tap: bool = gesture.release(id, screen_position)
	if gesture.points.is_empty() and not tap and _drawing_pointer != id and not CityFeedback.motion_reduced \
			and Time.get_ticks_usec() - _last_pan_usec < FLICK_WINDOW_USEC and _pan_velocity.length() > 1.5:
		_glide = _pan_velocity.limit_length(MAX_GLIDE)
	_pan_velocity = Vector3.ZERO
	if _drawing_pointer == id:
		_drawing_pointer = -2
		road_updated.emit(screen_position)
	elif tap and not road_drawing:
		world_tapped.emit(screen_position)
		var now: int = Time.get_ticks_msec()
		if not plain_view:
			_last_tap_msec = -100000
		elif now - _last_tap_msec < DOUBLE_TAP_MSEC and screen_position.distance_to(_last_tap_position) < DOUBLE_TAP_DISTANCE:
			_last_tap_msec = -100000
			zoom_step_at(screen_position)
		else:
			_last_tap_msec = now
			_last_tap_position = screen_position


func reset_gestures() -> void:
	if _drawing_pointer != -2:
		road_canceled.emit()
	_drawing_pointer = -2
	gesture.reset()
	_touches_down.clear()
	_glide = Vector3.ZERO
	_pan_velocity = Vector3.ZERO


func _mark_multiple_touches() -> void:
	for pointer: Dictionary in gesture.points.values():
		pointer.multiple = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		reset_gestures()
