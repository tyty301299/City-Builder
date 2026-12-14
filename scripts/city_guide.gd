class_name CityGuide
extends RefCounted
## Suggestions are previews only. They never place, charge, reward or modify a save.

const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]


static func suggest(map: DataMap, economy: CityEconomy, catalog: Array[Structure]) -> Dictionary:
	if map.is_creative():
		return {"message": economy.need(map)}
	var objective: Dictionary = CityScenario.current(map)
	if objective.is_empty():
		return {"message": "Ba chương đã hoàn thành. Hãy tiếp tục xây theo ý thích."}
	if economy.connected_roads.is_empty():
		return {"message": "Hãy bắt đầu thành phố mới để có đường vào, hoặc mở bản đã lưu."}
	var kind: int = CityEconomy.HOUSING
	var goal: int = 50
	match str(objective.rule):
		"roads": kind = CityEconomy.ROAD
		"homes": kind = CityEconomy.HOUSING
		"services": kind = CityEconomy.POWER if economy.power < 32 else CityEconomy.WATER
		"neighbors":
			goal = 20
			kind = _growth_kind(map, economy, goal, 0)
		"green", "shared_green": kind = CityEconomy.PARK
		"commerce": kind = CityEconomy.COMMERCE
		"capacity":
			goal = 200
			kind = CityEconomy.HOUSING if economy.housing_capacity < goal else (CityEconomy.POWER if economy.power < goal else CityEconomy.WATER)
		"square": kind = CityEconomy.PARK
		_:
			goal = 50 if str(objective.rule) == "neighborhood" else (100 if str(objective.rule) == "district" else 200)
			kind = _growth_kind(map, economy, goal, 0 if goal == 50 else 80)
	# Repair a current utility deficit before suggesting more housing capacity.
	if str(objective.rule) in ["neighbors", "neighborhood", "district", "capacity", "town"] and economy.target_population < economy.housing_capacity:
		kind = CityEconomy.POWER if economy.power < economy.housing_capacity else CityEconomy.WATER
	if kind == -1:
		return {"message": "Thành phố đang đón cư dân: %d/%d. Có thể chỉnh trang trong lúc chờ." % [map.population, goal]}
	if kind == -2:
		return {"message": "Giữ thu ≥ chi, đủ dịch vụ. Đã cân đối %d/3 kỳ; kỳ tiếp theo sau %d giây." % [map.stable_cycles, 10 - map.cycle_seconds]}
	var occupied: Dictionary = {}
	for cell: DataStructure in map.structures:
		occupied[cell.position] = true
	var frontier: Array[Vector2i] = _frontier(occupied, economy.connected_roads, map)
	if frontier.is_empty():
		if map.plot_tier < CityDevelopment.max_tier():
			return {"message": "Khu đất đang kín. Chọn Đất để xem mở rộng, hoặc chỉnh lại bố cục."}
		return {"message": "Đường đã kín công trình. Bán một ô ở đầu đường để mở lối, rồi nối dài đường."}
	var index: int = _catalog_index(kind, goal - economy.housing_capacity, map.peak_population, catalog, str(objective.rule) == "square")
	if index < 0:
		return {"message": "Chưa có công trình phù hợp được mở khóa."}
	var candidate: Vector2i = frontier[0]
	if kind == CityEconomy.PARK:
		var best_score: int = -1000000
		var found: bool = false
		var squares: bool = str(objective.rule) == "square"
		var candidates: Array[Vector2i] = frontier.duplicate()
		if not squares:
			candidates.clear()
			for x: int in range(BuildRules.MIN_CELL, BuildRules.MAX_CELL + 1):
				for z: int in range(BuildRules.MIN_CELL, BuildRules.MAX_CELL + 1):
					if CityDevelopment.owns(map, Vector2i(x, z)):
						candidates.append(Vector2i(x, z))
		for point: Vector2i in candidates:
			if occupied.has(point) or point == frontier[0]:
				continue
			var served: int = 0
			var newly_served: int = 0
			for home: Vector2i in economy.connected_home_cells:
				if CityEconomy.park_covers(point, home):
					served += 1
					if not economy.park_served_cells.has(home):
						newly_served += 1
			var score: int = newly_served * 100 + served * 10 - absi(point.x) - absi(point.y) - (20 if frontier.has(point) else 0)
			if served > 0 and score > best_score:
				found = true
				best_score = score
				candidate = point
		if not found:
			if squares:
				return _proposal(_catalog_index(CityEconomy.ROAD, 0, map.peak_population, catalog), frontier[0])
			return {"message": "Cần nhà cạnh đường trước khi chọn chỗ cho công viên."}
	elif kind != CityEconomy.ROAD:
		# Leave room to grow: never enclose the last road exits with guided builds.
		if frontier.size() <= 2:
			return _proposal(_catalog_index(CityEconomy.ROAD, 0, map.peak_population, catalog), frontier[0])
		candidate = frontier[1]
	return _proposal(index, candidate)


static func _growth_kind(map: DataMap, economy: CityEconomy, goal: int, happiness: int) -> int:
	if economy.housing_capacity < goal:
		return CityEconomy.HOUSING
	if economy.power < economy.housing_capacity:
		return CityEconomy.POWER
	if economy.water < economy.housing_capacity:
		return CityEconomy.WATER
	if economy.homes_with_park == 0 and goal >= 50 or economy.happiness < happiness:
		return CityEconomy.PARK
	if map.population < goal:
		return -1
	if economy.revenue(map.population) < economy.upkeep:
		if economy.commercial_income < floori(map.population * 0.35):
			return CityEconomy.COMMERCE
		return CityEconomy.PARK
	return -2


static func _catalog_index(kind: int, remaining: int, peak: int, catalog: Array[Structure], square: bool = false) -> int:
	var best: int = -1
	for i: int in range(catalog.size()):
		var structure: Structure = catalog[i]
		if structure.kind != kind or structure.unlock_population > peak:
			continue
		if square and structure.resource_path.get_file().get_basename() != "pavement-fountain":
			continue
		if best == -1:
			best = i
		elif kind == CityEconomy.HOUSING and structure.capacity <= remaining and structure.capacity > catalog[best].capacity:
			best = i
		elif kind != CityEconomy.HOUSING and structure.price < catalog[best].price:
			best = i
	return best


static func _frontier(occupied: Dictionary, roads: Dictionary, map: DataMap) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for road: Vector2i in roads:
		for direction: Vector2i in DIRECTIONS:
			var point: Vector2i = road + direction
			if CityDevelopment.owns(map, point) and not occupied.has(point) and not candidates.has(point):
				candidates.append(point)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var score_a: int = absi(a.y) * 20 + absi(a.x)
		var score_b: int = absi(b.y) * 20 + absi(b.x)
		return score_a < score_b if score_a != score_b else (a.x < b.x if a.x != b.x else a.y < b.y))
	return candidates


static func _proposal(index: int, cell: Vector2i) -> Dictionary:
	return {"index": index, "cell": cell, "message": "Vị trí gợi ý · Anh có thể chạm ô khác hoặc xoay. Chỉ trừ tiền khi bấm Xây."}
