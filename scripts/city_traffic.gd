class_name CityTraffic
extends Node3D
## Decorative road traffic. No trips, congestion, customers or simulation writes.

const CAR: PackedScene = preload("res://models/city_car.tscn")
const MAX_CARS: int = 6
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const COLORS: Array[Color] = [Color("d08145"), Color("e6d5a3"), Color("508c9e"), Color("ad6765"), Color("4ba988"), Color("9b82cf")]
const KINDS: Array[String] = ["sedan", "minibus", "pickup"]

var active: bool = false
var reduced_motion: bool = false
var cars: Array[Dictionary] = []
var _roads: Array[Vector2i] = []
var _network: Dictionary = {}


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
	var desired: int = mini(MAX_CARS, supported_population / 40 + 1) if supported_population >= 20 and _roads.size() >= 3 else 0
	while cars.size() > desired:
		var car: Dictionary = cars.pop_back()
		remove_child(car.node)
		(car.node as Node3D).queue_free()
	while cars.size() < desired:
		_spawn(cars.size())


func _process(delta: float) -> void:
	if not active or reduced_motion:
		return
	for car: Dictionary in cars:
		if car.wait_seconds > 0.0:
			car.wait_seconds = maxf(0.0, car.wait_seconds - delta)
			continue
		var node: Node3D = car.node
		var route: PackedVector3Array = car.route
		var remaining: float = clampf(delta, 0.0, 0.25) * float(car.speed)
		var hops: int = 0
		while remaining > 0.0 and hops < route.size() + 1:
			var target: Vector3 = route[(int(car.segment) + 1) % route.size()]
			var direction: Vector3 = target - node.position
			var distance: float = direction.length()
			if distance > 0.001:
				node.rotation.y = atan2(direction.x, direction.z)
			if distance <= remaining:
				node.position = target
				remaining -= distance
				car.segment = (int(car.segment) + 1) % route.size()
				if car.kind == "minibus" and car.segment == route.size() / 2:
					car.wait_seconds = 1.6
					break
				hops += 1
			else:
				node.position = node.position.move_toward(target, remaining)
				remaining = 0.0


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


func _spawn(index: int) -> void:
	var route: PackedVector3Array = route_for(index)
	if route.size() < 2:
		return
	var node := CAR.instantiate() as Node3D
	add_child(node)
	var initial: int = (index * 2) % (route.size() - 1)
	node.position = route[initial]
	var direction: Vector3 = route[initial + 1] - node.position
	node.rotation.y = atan2(direction.x, direction.z)
	var material := StandardMaterial3D.new()
	material.albedo_color = COLORS[index % COLORS.size()]
	(node.get_node("Body") as MeshInstance3D).material_override = material
	var kind := KINDS[index % KINDS.size()]
	var cabin: Node3D = node.get_node("Cabin")
	# Reuse the same four meshes for each silhouette.
	if kind == "minibus":
		node.scale = Vector3(1.12, 1.25, 1.55)
		cabin.scale = Vector3(1.08, 1.1, 1.85)
		cabin.position.z = 0.0
	elif kind == "pickup":
		node.scale.z = 1.18
		cabin.scale = Vector3(1.0, 1.2, 0.72)
		cabin.position.z = 0.055
	cars.append({"node": node, "route": route, "segment": initial, "kind": kind,
		"wait_seconds": 0.0, "speed": 0.68 if kind == "minibus" else 0.86 + (index % 3) * 0.08})


func _clear() -> void:
	for car: Dictionary in cars:
		remove_child(car.node)
		(car.node as Node3D).queue_free()
	cars.clear()


static func _point(cell: Vector2i) -> Vector3:
	return Vector3(cell.x - 0.08, 0.065, cell.y - 0.08)
