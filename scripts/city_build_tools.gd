class_name CityBuildTools
extends RefCounted
## Plans edits without changing the live map, money or save data.

const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const ROAD_SHAPES: Dictionary = {"road-straight": 10, "road-corner": 6, "road-split": 7, "road-intersection": 15}


static func road_path(start: Vector2i, finish: Vector2i, horizontal_first: bool = true) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	# Reject distant ray projections before allocating a potentially huge route.
	if not BuildRules.contains(start) or not BuildRules.contains(finish):
		return result
	var cell: Vector2i = start
	result.append(cell)
	while cell != finish:
		if (horizontal_first and cell.x != finish.x) or cell.y == finish.y:
			cell.x += signi(finish.x - cell.x)
		else:
			cell.y += signi(finish.y - cell.y)
		result.append(cell)
	return result


static func road_plan(state: DataMap, catalog: Array[Structure], path: Array[Vector2i]) -> Dictionary:
	var plan: Dictionary = {"error": "", "cost": 0, "new_cells": [], "updates": []}
	if path.is_empty():
		plan.error = "Kéo trên khu đất để vẽ đường."
		return plan
	var types: Dictionary = {}
	for i: int in range(catalog.size()):
		types[catalog[i].resource_path.get_file().get_basename()] = i
	for name: String in ROAD_SHAPES:
		if not types.has(name):
			plan.error = "Chưa có đủ mẫu đường để tự ghép."
			return plan
	var occupied: Dictionary = {}
	for entry: DataStructure in state.structures:
		occupied[entry.position] = entry.structure
	var visited: Dictionary = {}
	var candidates: Dictionary = {}
	for cell: Vector2i in path:
		if not BuildRules.contains(cell):
			plan.error = "Vị trí nằm ngoài khu đất."
			return plan
		if not CityDevelopment.owns(state, cell):
			plan.error = "Tuyến đi qua đất chưa mở. Chọn Đất để xem mở rộng."
			return plan
		if visited.has(cell):
			continue
		visited[cell] = true
		if occupied.has(cell):
			if catalog[int(occupied[cell])].kind != CityEconomy.ROAD:
				plan.error = "Tuyến đi qua công trình. Hãy đổi tuyến."
		else:
			plan.new_cells.append(cell)
			occupied[cell] = types["road-straight"]
		candidates[cell] = true
		for direction: Vector2i in DIRECTIONS:
			candidates[cell + direction] = true
	plan.cost = 0 if state.is_creative() else plan.new_cells.size() * catalog[int(types["road-straight"])].price
	if not str(plan.error).is_empty():
		return plan
	for cell: Vector2i in candidates:
		if not occupied.has(cell):
			continue
		var item: int = occupied[cell]
		var name: String = catalog[item].resource_path.get_file().get_basename()
		# Decorative lightpost roads keep their model and resale value.
		if not ROAD_SHAPES.has(name):
			continue
		var mask: int = 0
		for i: int in range(DIRECTIONS.size()):
			var neighbor: Vector2i = cell + DIRECTIONS[i]
			if occupied.has(neighbor) and catalog[int(occupied[neighbor])].kind == CityEconomy.ROAD:
				mask |= 1 << i
		if mask in [0, 2, 8]:
			mask = 10
		elif mask in [1, 4]:
			mask = 5
		for shape: String in ROAD_SHAPES:
			for turn: int in range(4):
				if rotated_mask(int(ROAD_SHAPES[shape]), turn) == mask:
					plan.updates.append({"cell": cell, "item": types[shape], "turn": turn})
					break
			if not plan.updates.is_empty() and plan.updates.back().cell == cell:
				break
	if plan.new_cells.is_empty():
		plan.error = "Tuyến này đã có đường. Hãy kéo thêm ô mới."
	elif state.cash < int(plan.cost):
		plan.error = "Chưa đủ tiền cho cả tuyến · Cần $%d." % plan.cost
	return plan


static func rotated_mask(mask: int, turns: int) -> int:
	for i: int in range(turns):
		mask = (mask >> 1) | ((mask & 1) << 3)
	return mask
