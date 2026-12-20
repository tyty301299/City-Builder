class_name CityTraffic
extends Node3D
## Decorative road traffic. No trips, congestion, customers or simulation writes.
## Routes stay on connected road edges; vehicles keep to the right-hand lane,
## ease off at turns and hold back behind the vehicle ahead. On sculpted land they
## ride the road surface (terrain.surface_y, bridge decks included), pitch with the
## slope and ease a little uphill / roll a little faster downhill.

const MODELS: Dictionary = {
	"hatch": preload("res://models/modern/hatch.tscn"),
	"suv": preload("res://models/modern/suv.tscn"),
	"ute": preload("res://models/modern/ute.tscn"),
	"van": preload("res://models/modern/van.tscn"),
	"bus": preload("res://models/modern/bus.tscn"),
	"bike": preload("res://models/modern/bicycle.tscn"),
	"scooter": preload("res://models/modern/scooter.tscn"),
}
const MAX_CARS: int = 14
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
## Route points are stored 0.08 off the cell centre; the lane is offset from the real centre.
const ROUTE_OFFSET: float = 0.08
const CAR_LANE: float = 0.15
const SCOOTER_LANE: float = 0.25
const ROAD_HEIGHT: float = 0.065
## A Western suburb's mix: mostly cars (hatchbacks, SUVs, utes), a delivery van, a
## couple of bicycles, one bus once the city is busy and a rare scooter.
const KINDS: Array[String] = ["hatch", "suv", "bike", "ute", "hatch", "van", "suv", "bus", "hatch", "bike", "suv", "ute", "hatch", "scooter"]
## Kinds that count as cars; bikes and scooters keep to the kerb-side lane.
const CARS: Array[String] = ["hatch", "suv", "ute"]
const KERB_SIDE: Array[String] = ["bike", "scooter"]
const LENGTHS: Dictionary = {"hatch": 0.29, "suv": 0.33, "ute": 0.35, "van": 0.37, "bus": 0.53, "bike": 0.14, "scooter": 0.16}
const PAINT: Array[Color] = [Color("c8553d"), Color("fffcf4"), Color("7184a5"), Color("3a3f45"), Color("b9c0c7"), Color("4fa6a8"), Color("edc76a"), Color("2f4f7f"), Color("8f2f2a")]
const VAN_PAINT: Array[Color] = [Color("e8913a"), Color("2f8a57"), Color("d64933"), Color("2f4f7f")]
const BUS_PAINT: Array[Color] = [Color("2f8a57"), Color("2f4f7f"), Color("c8553d")]
const SHIRTS: Array[Color] = [Color("fffcf4"), Color("f0a8a0"), Color("8fd3c1"), Color("edc76a"), Color("7184a5"), Color("c8553d")]
const HELMETS: Array[Color] = [Color("edc76a"), Color("fffcf4"), Color("d64933"), Color("4fa6a8"), Color("3a3f45")]
## Grade response: speed scales by 1 - grade * SLOPE_PACE, kept within the clamp below.
const SLOPE_PACE: float = 0.45
const SLOPE_SLOWEST: float = 0.82
const SLOPE_FASTEST: float = 1.12

var active: bool = false
var reduced_motion: bool = false
var cars: Array[Dictionary] = []
var _roads: Array[Vector2i] = []
var _network: Dictionary = {}
## Sculpted land under the roads; null means the old flat ground (menu backdrop, tests).
var terrain: CityTerrain


func rebuild(economy: CityEconomy, supported_population: int) -> void:
	var roads: Array[Vector2i] = []
	roads.assign(economy.connected_roads.keys())
	roads.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x if a.x != b.x else a.y < b.y)
	if roads != _roads:
		_clear()
		_roads = roads
		_network = economy.connected_roads.duplicate()
	update_population(supported_population)


func update_population(supported_population: int) -> void:
	var desired: int = 0
	if supported_population >= 20 and _roads.size() >= 3:
		# Roughly one vehicle per 18 residents, never more than the road can show cleanly.
		desired = mini(capacity(), supported_population / 18 + 1)
	while cars.size() > desired:
		var car: Dictionary = cars.pop_back()
		remove_child(car.node)
		(car.node as Node3D).queue_free()
	while cars.size() < desired:
		if not _spawn(cars.size()):
			break


## Short networks get fewer vehicles so a few road tiles never turn into a jam.
func capacity() -> int:
	return mini(MAX_CARS, maxi(2, _roads.size()))


func _process(delta: float) -> void:
	if not active or reduced_motion:
		return
	var step: float = clampf(delta, 0.0, 0.25)
	var turn_weight: float = 1.0 - exp(-11.0 * step)
	for car: Dictionary in cars:
		# Buses pause at the far end of their route, as at a stop.
		if float(car.get("wait_seconds", 0.0)) > 0.0:
			car.wait_seconds = maxf(0.0, float(car.wait_seconds) - step)
			continue
		var route: PackedVector3Array = car.route
		var position_value: Vector3 = car.position
		var segment: int = car.segment
		var target: Vector3 = route[(segment + 1) % route.size()]
		var to_target: Vector3 = target - position_value
		var distance: float = to_target.length()
		# Ease off ahead of a turn or U-turn so vehicles corner instead of snapping.
		var factor: float = 1.0
		var after: Vector3 = route[(segment + 2) % route.size()] - target
		if distance < 0.42 and distance > 0.0001 and after.length_squared() > 0.0001:
			var bend: float = to_target.normalized().dot(after.normalized())
			if bend < 0.7:
				factor = lerpf(0.45, 1.0, clampf(distance / 0.42, 0.0, 1.0))
		factor = minf(factor, _clearance(car))
		# Subtle: a vehicle labours a little up a hill and rolls a little faster down it.
		factor *= clampf(1.0 - float(car.get("grade", 0.0)) * SLOPE_PACE, SLOPE_SLOWEST, SLOPE_FASTEST)
		var remaining: float = step * float(car.speed) * factor
		var hops: int = 0
		while remaining > 0.0 and hops < route.size() + 1:
			target = route[(segment + 1) % route.size()]
			to_target = target - position_value
			distance = to_target.length()
			if distance > 0.001:
				car.goal = atan2(to_target.x, to_target.z)
			if distance <= remaining:
				position_value = target
				remaining -= distance
				segment = (segment + 1) % route.size()
				hops += 1
				if car.kind == "bus" and segment == route.size() / 2:
					car.wait_seconds = 1.6
					break
			else:
				position_value = position_value.move_toward(target, remaining)
				remaining = 0.0
		car.position = position_value
		car.segment = segment
		car.heading = lerp_angle(float(car.heading), float(car.goal), turn_weight)
		_place(car)


## Vehicles already on the road ahead in the same direction slow this one down,
## keeping a bumper gap that accounts for both vehicle lengths.
func _clearance(car: Dictionary) -> float:
	var node: Node3D = car.node
	var heading: float = car.heading
	var forward := Vector3(sin(heading), 0.0, cos(heading))
	var gap: float = 1.0
	for other: Dictionary in cars:
		if other.node == node:
			continue
		var offset: Vector3 = (other.node as Node3D).position - node.position
		var ahead: float = offset.dot(forward)
		if ahead <= 0.0 or ahead > 0.8:
			continue
		var side: float = absf(offset.dot(Vector3(-forward.z, 0.0, forward.x)))
		if side < 0.14 and forward.dot(Vector3(sin(float(other.heading)), 0.0, cos(float(other.heading)))) > 0.3:
			var stop: float = (float(car.length) + float(other.length)) * 0.5 + 0.06
			gap = minf(gap, clampf((ahead - stop) / 0.2, 0.0, 1.0))
	return gap


## Sits the vehicle on the road surface and pitches it along the slope (never rolls).
## The grade comes from the surface half a body ahead and behind the centre.
func _place(car: Dictionary) -> void:
	var node: Node3D = car.node
	var point: Vector3 = _lane_point(car)
	var heading: float = car.heading
	var pitch: float = 0.0
	var grade: float = 0.0
	if terrain != null:
		var reach: float = maxf(float(car.length) * 0.5, 0.1)
		var forward := Vector3(sin(heading), 0.0, cos(heading)) * reach
		var front: float = terrain.surface_y(point.x + forward.x, point.z + forward.z)
		var back: float = terrain.surface_y(point.x - forward.x, point.z - forward.z)
		grade = (front - back) / (reach * 2.0)
		pitch = atan(grade)
		point.y = terrain.surface_y(point.x, point.z) + ROAD_HEIGHT
	car.grade = grade
	node.position = point
	# Euler order YXZ: yaw first, then pitch about the vehicle's own side axis.
	node.rotation = Vector3(-pitch, heading, 0.0)


## Right-hand side of the direction of travel, offset from the real road centre.
## The y is the flat-ground lane height; _place lifts it onto the surface.
static func _lane_point(car: Dictionary) -> Vector3:
	var heading: float = car.heading
	var centre: Vector3 = car.position + Vector3(ROUTE_OFFSET, 0.0, ROUTE_OFFSET)
	return Vector3(centre.x - cos(heading) * float(car.lane), ROAD_HEIGHT, centre.z + sin(heading) * float(car.lane))


## Re-seat every vehicle after the land under the roads changed (also when paused).
func reground() -> void:
	for car: Dictionary in cars:
		_place(car)


func route_for(index: int) -> PackedVector3Array:
	var route := PackedVector3Array()
	if _roads.is_empty():
		return route
	var current: Vector2i = _roads[(index * 5) % _roads.size()]
	var previous := Vector2i(1000, 1000)
	route.append(_point(current))
	for step: int in range(10):
		var choices: Array[Vector2i] = []
		for direction: Vector2i in DIRECTIONS:
			var neighbor: Vector2i = current + direction
			if _network.has(neighbor) and neighbor != previous:
				choices.append(neighbor)
		if choices.is_empty():
			if not _network.has(previous):
				break
			choices.append(previous)
		previous = current
		current = choices[(index + step) % choices.size()]
		route.append(_point(current))
	# Retrace actual edges instead of joining distant endpoints diagonally.
	for i: int in range(route.size() - 2, -1, -1):
		route.append(route[i])
	return route


func _spawn(index: int) -> bool:
	var route: PackedVector3Array = route_for(index)
	if route.size() < 2:
		return false
	var kind: String = KINDS[index % KINDS.size()]
	var lane: float = SCOOTER_LANE if KERB_SIDE.has(kind) else CAR_LANE
	# Spread starts along the route and never drop a vehicle onto another one;
	# a crowded network simply waits for a later population update.
	var initial: int = (index * 2) % (route.size() - 1)
	for attempt: int in range(route.size() - 1):
		var segment: int = (initial + attempt) % (route.size() - 1)
		var direction: Vector3 = route[segment + 1] - route[segment]
		var car: Dictionary = {"route": route, "segment": segment, "position": route[segment], "heading": atan2(direction.x, direction.z),
			"goal": atan2(direction.x, direction.z), "lane": lane, "kind": kind, "length": LENGTHS.get(kind, 0.31), "wait_seconds": 0.0,
			"speed": {"bus": 0.55, "van": 0.72, "bike": 0.6 + (index % 3) * 0.04, "scooter": 0.95}.get(kind, 0.78 + (index % 3) * 0.08)}
		var spot: Vector3 = _lane_point(car)
		if not _free_at(spot):
			continue
		var node := MeshInstance3D.new()
		node.mesh = _mesh(kind, index)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		car.node = node
		_place(car)
		cars.append(car)
		return true
	return false


func _free_at(spot: Vector3) -> bool:
	for other: Dictionary in cars:
		var at: Vector3 = (other.node as Node3D).position
		if Vector2(at.x, at.z).distance_to(Vector2(spot.x, spot.z)) < 0.45:
			return false
	return true


## One baked, single-surface mesh per kind and colour (cached by ToyMesh).
func _mesh(kind: String, index: int) -> Mesh:
	var scene: PackedScene = MODELS.get(kind, MODELS["hatch"])
	match kind:
		"bike", "scooter":
			return ToyMesh.bake(scene, {"Paint": PAINT[(index + 2) % PAINT.size()], "Shirt": SHIRTS[index % SHIRTS.size()], "Helmet": HELMETS[index % HELMETS.size()]})
		"van":
			return ToyMesh.bake(scene, {"Paint": VAN_PAINT[index % VAN_PAINT.size()]})
		"bus":
			return ToyMesh.bake(scene, {"Paint": BUS_PAINT[index % BUS_PAINT.size()]})
	return ToyMesh.bake(scene, {"Paint": PAINT[(index * 3 + kind.length()) % PAINT.size()]})


func _clear() -> void:
	for car: Dictionary in cars:
		remove_child(car.node)
		(car.node as Node3D).queue_free()
	cars.clear()


static func _point(cell: Vector2i) -> Vector3:
	return Vector3(cell.x - ROUTE_OFFSET, ROAD_HEIGHT, cell.y - ROUTE_OFFSET)
