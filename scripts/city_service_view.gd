class_name CityServiceView
extends RefCounted
## Read-only explanations of the same road, utility and park rules as the economy.

const LAYERS: Array[String] = ["roads", "power", "water", "parks"]
const NAMES: Dictionary = {"roads": "Đường", "power": "Điện", "water": "Nước", "parks": "Công viên"}
const GOOD: int = 0
const WARNING: int = 1
const BLOCKED: int = 2
const SOURCE: int = 3


static func describe(layer: String, cell: DataStructure, economy: CityEconomy, catalog: Array[Structure]) -> Dictionary:
	var kind: int = catalog[cell.structure].kind
	var connected: bool = economy._next_to_road(cell.position)
	if layer == "roads":
		if kind == CityEconomy.ROAD:
			return _result(GOOD, "Đường nối về lối vào") if economy.connected_roads.has(cell.position) else _result(BLOCKED, "Đường chưa nối về lối vào")
		if kind in [CityEconomy.HOUSING, CityEconomy.COMMERCE, CityEconomy.POWER, CityEconomy.WATER]:
			return _result(GOOD, "Cạnh đường nối về lối vào") if connected else _result(BLOCKED, "Thiếu đường · Nối đường cạnh công trình về lối vào")
	elif layer in ["power", "water"]:
		var source_kind: int = CityEconomy.POWER if layer == "power" else CityEconomy.WATER
		var capacity: int = economy.power if layer == "power" else economy.water
		var name: String = str(NAMES[layer]).to_lower()
		if kind == source_kind:
			return _result(SOURCE, "Nguồn %s đang góp %d công suất" % [name, catalog[cell.structure].capacity]) if connected else _result(BLOCKED, "Trạm chưa nối đường · Chưa góp công suất")
		if kind == CityEconomy.HOUSING:
			if not connected:
				return _result(BLOCKED, "Nhà chưa nối đường · Nối về lối vào trước")
			if capacity == 0:
				return _result(BLOCKED, "Chưa có nguồn %s hoạt động" % name)
			if capacity < economy.housing_capacity:
				return _result(WARNING, "Thiếu %s chung · %d/%d chỗ ở; thêm trạm cạnh đường nối" % [name, capacity, economy.housing_capacity])
			return _result(GOOD, "Đủ %s cho chỗ ở đã nối đường" % name)
	elif layer == "parks":
		if kind == CityEconomy.PARK:
			return _result(SOURCE, "Vùng phục vụ: tối đa %d ô theo các cạnh lưới" % CityEconomy.PARK_RADIUS)
		if kind == CityEconomy.HOUSING:
			if not connected:
				return _result(BLOCKED, "Nhà chưa nối đường · Chưa tính phục vụ công viên")
			return _result(GOOD, "Nhà trong vùng công viên") if economy.park_served_cells.has(cell.position) else _result(WARNING, "Chưa có công viên trong 3 ô · Đặt khu xanh gần nhà")
	return {}


static func entries(layer: String, map: DataMap, economy: CityEconomy, catalog: Array[Structure]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cell: DataStructure in map.structures:
		var status: Dictionary = describe(layer, cell, economy, catalog)
		if not status.is_empty():
			status.cell = cell.position
			status.item = cell.structure
			result.append(status)
	return result


static func summary(layer: String, economy: CityEconomy) -> String:
	match layer:
		"roads": return "%d/%d ô đường nối về lối vào · Chạm công trình để xem lý do" % [economy.connected_roads.size(), economy.roads]
		"power", "water":
			return "Công suất chung: %d / %d chỗ ở\nTính toàn thành phố, không có dây/ống riêng từng nhà" % [economy.power if layer == "power" else economy.water, economy.housing_capacity]
		"parks": return "%d/%d nhà nối đường có công viên · Vùng phục vụ tối đa 3 ô theo cạnh lưới" % [economy.homes_with_park, economy.connected_houses]
	return ""


static func park_coverage(map: DataMap, catalog: Array[Structure]) -> Array[Vector2i]:
	var covered: Dictionary = {}
	for cell: DataStructure in map.structures:
		if catalog[cell.structure].kind != CityEconomy.PARK:
			continue
		for x: int in range(-CityEconomy.PARK_RADIUS, CityEconomy.PARK_RADIUS + 1):
			for y: int in range(-CityEconomy.PARK_RADIUS, CityEconomy.PARK_RADIUS + 1):
				var point: Vector2i = cell.position + Vector2i(x, y)
				if CityDevelopment.owns(map, point) and CityEconomy.park_covers(cell.position, point):
					covered[point] = true
	var result: Array[Vector2i] = []
	result.assign(covered.keys())
	return result


static func _result(status: int, message: String) -> Dictionary:
	return {"status": status, "message": message}
