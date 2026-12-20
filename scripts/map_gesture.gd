class_name MapGesture
extends RefCounted
## Screen-space gesture state, independently testable without a renderer.
##
## Two fingers first move a few pixels before the gesture is classified:
## - "tilt": both fingers side by side slide up or down together (pitch the camera);
## - "free": anything else pans, pinch-zooms and twists at the same time.

const DRAG_THRESHOLD: float = 10.0
const PAIR_THRESHOLD: float = 14.0
var points: Dictionary = {}
## "", "free" or "tilt" while exactly two fingers are down.
var pair_mode: String = ""
var _pair_start: Dictionary = {}
var _reference_center := Vector2.ZERO
var _reference_distance: float = 0.0
var _reference_angle: float = 0.0


func press(id: int, position: Vector2) -> void:
	points[id] = {"position": position, "origin": position, "moved": false, "multiple": false}
	if points.size() > 1:
		for key: int in points:
			points[key]["multiple"] = true
	_begin_pair()


func drag(id: int, position: Vector2) -> Dictionary:
	if not points.has(id):
		return {}
	var previous: Vector2 = points[id]["position"]
	points[id]["position"] = position
	if position.distance_to(points[id]["origin"]) >= DRAG_THRESHOLD:
		points[id]["moved"] = true
	if points.size() == 2:
		return _pair_change()
	if points.size() == 1 and points[id]["moved"]:
		return {"from": previous, "to": position}
	return {}


func release(id: int, position: Vector2) -> bool:
	if not points.has(id):
		return false
	var point: Dictionary = points[id]
	points.erase(id)
	_begin_pair()
	return not point["multiple"] and not point["moved"] and position.distance_to(point["origin"]) < DRAG_THRESHOLD


func reset() -> void:
	points.clear()
	_begin_pair()


func _begin_pair() -> void:
	pair_mode = ""
	_pair_start.clear()
	if points.size() != 2:
		return
	for key: int in points:
		_pair_start[key] = points[key]["position"]
	_reference_center = _center()
	_reference_distance = _distance()
	_reference_angle = _angle()


func _pair_change() -> Dictionary:
	if pair_mode.is_empty():
		var moves: Array[Vector2] = []
		for key: int in points:
			moves.append(Vector2(points[key]["position"]) - Vector2(_pair_start.get(key, points[key]["position"])))
		if maxf(moves[0].length(), moves[1].length()) < PAIR_THRESHOLD:
			return {}
		var values: Array = points.values()
		var across: Vector2 = Vector2(values[1]["position"]) - Vector2(values[0]["position"])
		var vertical: bool = true
		for move: Vector2 in moves:
			vertical = vertical and absf(move.y) > 5.0 and absf(move.y) > absf(move.x) * 2.0
		vertical = vertical and signf(moves[0].y) == signf(moves[1].y)
		pair_mode = "tilt" if vertical and absf(across.y) < absf(across.x) * 0.8 else "free"
	var center: Vector2 = _center()
	var change: Dictionary = {"pair": true}
	if pair_mode == "tilt":
		change["tilt"] = center.y - _reference_center.y
	else:
		var distance: float = _distance()
		change["zoom"] = _reference_distance / distance if distance > 2.0 and _reference_distance > 2.0 else 1.0
		change["from"] = _reference_center
		change["to"] = center
		change["twist"] = wrapf(_angle() - _reference_angle, -PI, PI) if distance > 24.0 and _reference_distance > 24.0 else 0.0
		_reference_distance = distance
		_reference_angle = _angle()
	_reference_center = center
	return change


func _distance() -> float:
	if points.size() != 2:
		return 0.0
	var values: Array = points.values()
	var first: Vector2 = values[0]["position"]
	return first.distance_to(values[1]["position"])


func _angle() -> float:
	if points.size() != 2:
		return 0.0
	var values: Array = points.values()
	return (Vector2(values[1]["position"]) - Vector2(values[0]["position"])).angle()


func _center() -> Vector2:
	var center := Vector2.ZERO
	for point: Dictionary in points.values():
		center += Vector2(point.position)
	return center / maxf(points.size(), 1)
