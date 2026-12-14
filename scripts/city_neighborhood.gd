class_name CityNeighborhood
extends RefCounted
## Optional layout project, derived from existing cells; no new rewards/save fields.

const REQUIRED_HOMES: int = 3
const UNLOCK_POPULATION: int = 50
const FOUNTAIN_ID: String = "pavement-fountain"


static func report(map: DataMap, economy: CityEconomy, catalog: Array[Structure]) -> Dictionary:
	var homes: Dictionary = {}
	for home: Vector2i in economy.connected_home_cells:
		homes[home] = true
	var best: Vector2i = Vector2i.ZERO
	var best_count: int = 0
	var found: bool = false
	for cell: DataStructure in map.structures:
		if catalog[cell.structure].resource_path.get_file().get_basename() != FOUNTAIN_ID or not economy._next_to_road(cell.position):
			continue
		var count: int = _nearby(cell.position, homes)
		if not found or count > best_count or (count == best_count and _before(cell.position, best)):
			found = true
			best = cell.position
			best_count = count
	var unlocked: bool = map.is_creative() or map.peak_population >= UNLOCK_POPULATION
	var price: int = 0
	var upkeep: int = 0
	for structure: Structure in catalog:
		if structure.resource_path.get_file().get_basename() == FOUNTAIN_ID:
			price = structure.price
			upkeep = structure.upkeep
	return {"unlocked": unlocked, "complete": unlocked and found and best_count >= REQUIRED_HOMES, "found": found, "cell": best, "homes": best_count, "required": REQUIRED_HOMES, "active": mini(map.population, economy.target_population) > 0, "price": price, "upkeep": upkeep, "creative": map.is_creative()}


static func suggest(map: DataMap, economy: CityEconomy, catalog: Array[Structure]) -> Dictionary:
	var state: Dictionary = report(map, economy, catalog)
	if not bool(state.unlocked):
		return {"message": "Dự án mở khi thành phố từng đạt 50 cư dân."}
	if bool(state.complete):
		return {"inspect": true, "cell": state.cell}
	var index: int = -1
	var occupied: Dictionary = {}
	var homes: Dictionary = {}
	for i: int in range(catalog.size()):
		if catalog[i].resource_path.get_file().get_basename() == FOUNTAIN_ID:
			index = i
	for cell: DataStructure in map.structures:
		occupied[cell.position] = true
	for home: Vector2i in economy.connected_home_cells:
		homes[home] = true
	if index < 0:
		return {"message": "Chưa có mẫu đài phun nước."}
	var best_count: int = -1
	var best := Vector2i.ZERO
	var candidates: Dictionary = {}
	for road: Vector2i in economy.connected_roads:
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var point: Vector2i = road + direction
			if not occupied.has(point) and CityDevelopment.owns(map, point):
				candidates[point] = true
	for point: Vector2i in candidates:
		var count: int = _nearby(point, homes)
		if count > best_count or (count == best_count and _before(point, best)):
			best_count = count
			best = point
	if best_count < REQUIRED_HOMES:
		return {"message": "Cần một ô trống cạnh đường nối và gần ít nhất 3 nhà trong 3 ô. Thêm nhà hoặc chỉnh bố cục rồi thử lại."}
	return {"index": index, "cell": best, "homes": best_count}


static func _nearby(point: Vector2i, homes: Dictionary) -> int:
	var count: int = 0
	for x: int in range(-CityEconomy.PARK_RADIUS, CityEconomy.PARK_RADIUS + 1):
		for y: int in range(-CityEconomy.PARK_RADIUS, CityEconomy.PARK_RADIUS + 1):
			if absi(x) + absi(y) <= CityEconomy.PARK_RADIUS and homes.has(point + Vector2i(x, y)):
				count += 1
	return count


static func _before(a: Vector2i, b: Vector2i) -> bool:
	return a.x < b.x if a.x != b.x else a.y < b.y
