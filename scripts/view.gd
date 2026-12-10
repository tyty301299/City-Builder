extends Node3D

signal world_tapped(position: Vector2)

const SPEED: float = 12.0
var camera_position: Vector3 = Vector3.ZERO
var camera_rotation: Vector3 = Vector3.ZERO
var zoom: float = 42.0
var gesture := MapGesture.new()
var input_enabled: bool = true
@onready var camera: Camera3D = $Camera


func _ready() -> void:
	camera_position = position
	camera_rotation = rotation_degrees
	camera.position.z = zoom


func _process(delta: float) -> void:
	if input_enabled:
		var direction := Input.get_vector("camera_left", "camera_right", "camera_forward", "camera_back")
		camera_position += Vector3(direction.x, 0.0, direction.y).rotated(Vector3.UP, rotation.y) * SPEED * delta
		camera_position.x = clampf(camera_position.x, -18.0, 18.0)
		camera_position.z = clampf(camera_position.z, -18.0, 18.0)
	var weight: float = 1.0 - exp(-10.0 * delta)
	position = position.lerp(camera_position, weight)
	rotation_degrees = rotation_degrees.lerp(camera_rotation, weight)
	camera.position = camera.position.lerp(Vector3(0, 0, zoom), weight)


func _input(event: InputEvent) -> void:
	# Clear accepted pointers even if UI consumes the release. Defer until after
	# _unhandled_input, so a normal world tap can still finish its gesture.
	if event is InputEventScreenTouch and not event.pressed:
		call_deferred("_discard_pointer", event.index)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		call_deferred("_discard_pointer", -1)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			gesture.points.erase(event.index)
		elif event.pressed:
			gesture.press(event.index, event.position)
		elif gesture.release(event.index, event.position):
			world_tapped.emit(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_apply_gesture(gesture.drag(event.index, event.position))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				gesture.press(-1, event.position)
			elif gesture.release(-1, event.position):
				world_tapped.emit(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom(zoom - 3.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom(zoom + 3.0)
	elif event is InputEventMouseMotion:
		if Input.is_action_pressed("camera_rotate"):
			camera_rotation.y -= event.relative.x * 0.2
		else:
			_apply_gesture(gesture.drag(-1, event.position))
	elif event.is_action_pressed("camera_center"):
		center_camera()


func set_zoom(value: float) -> void:
	zoom = clampf(value, 22.0, 100.0)


func rotate_camera() -> void:
	camera_rotation.y += 90.0


func center_camera() -> void:
	camera_position = Vector3.ZERO


func focus_cell(cell: Vector2i, immediate: bool = false) -> void:
	camera_position = Vector3(cell.x, 0.0, cell.y)
	if immediate:
		position = camera_position


func _apply_gesture(change: Dictionary) -> void:
	if change.has("zoom"):
		set_zoom(zoom * float(change["zoom"]))
	elif change.has("from"):
		var plane := Plane(Vector3.UP, 0.0)
		var before: Variant = plane.intersects_ray(camera.project_ray_origin(change["from"]), camera.project_ray_normal(change["from"]))
		var after: Variant = plane.intersects_ray(camera.project_ray_origin(change["to"]), camera.project_ray_normal(change["to"]))
		if before != null and after != null:
			camera_position += before - after


func _discard_pointer(id: int) -> void:
	gesture.points.erase(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		gesture.reset()
