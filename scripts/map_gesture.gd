class_name MapGesture
extends RefCounted
## Screen-space gesture state, independently testable without a renderer.

const DRAG_THRESHOLD: float = 10.0
var points: Dictionary = {}


func press(id: int, position: Vector2) -> void:
	points[id] = {"position": position, "origin": position, "moved": false, "multiple": false}
	if points.size() > 1:
		for key: int in points:
			points[key]["multiple"] = true


func drag(id: int, position: Vector2) -> Dictionary:
	if not points.has(id):
		return {}
	var previous: Vector2 = points[id]["position"]
	var old_distance: float = _distance()
	var old_center: Vector2 = _center()
	points[id]["position"] = position
	if position.distance_to(points[id]["origin"]) >= DRAG_THRESHOLD:
		points[id]["moved"] = true
	if points.size() == 2:
		var new_distance: float = _distance()
		return {"zoom": old_distance / new_distance if new_distance > 2.0 and old_distance > 2.0 else 1.0, "from": old_center, "to": _center()}
	if points.size() == 1 and points[id]["moved"]:
		return {"from": previous, "to": position}
	return {}


func release(id: int, position: Vector2) -> bool:
	if not points.has(id):
		return false
	var point: Dictionary = points[id]
	points.erase(id)
	return not point["multiple"] and not point["moved"] and position.distance_to(point["origin"]) < DRAG_THRESHOLD


func reset() -> void:
	points.clear()


func _distance() -> float:
	if points.size() != 2:
		return 0.0
	var values: Array = points.values()
	var first: Vector2 = values[0]["position"]
	return first.distance_to(values[1]["position"])


func _center() -> Vector2:
	var center := Vector2.ZERO
	for point: Dictionary in points.values():
		center += Vector2(point.position)
	return center / maxf(points.size(), 1)
