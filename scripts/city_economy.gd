class_name CityEconomy
extends RefCounted
## Aggregate prototype simulation; no per-citizen actors or traffic simulation.

const ROAD: int = 1
const HOUSING: int = 2
const COMMERCE: int = 3
const PARK: int = 4
const POWER: int = 5
const WATER: int = 6
const SERVICE_GRACE_SECONDS: int = 20
const PARK_RADIUS: int = 3
const FULL_TAX_RESIDENTS := 100
const RECOVERY_PEAK := 200

var roads: int = 0
var connected_houses: int = 0
var housing_capacity: int = 0
var power: int = 0
var water: int = 0
var parks: int = 0
var upkeep: int = 0
var commercial_income: int = 0
var happiness: int = 100
var target_population: int = 0
var connected_roads: Dictionary = {}
var homes_with_park: int = 0
var community_squares: int = 0
var connected_home_cells: Array[Vector2i] = []
var park_served_cells: Array[Vector2i] = []
var _park_coverage: float = 0.0
var _station_prices: Dictionary = {}


func rebuild(map: DataMap, catalog: Array[Structure]) -> void:
	_station_prices.clear()
	for item: Structure in catalog:
		if item.kind in [POWER, WATER]:
			_station_prices[item.kind] = mini(item.price, _station_prices.get(item.kind, item.price))
	roads = 0
	connected_houses = 0
	housing_capacity = 0
	power = 0
	water = 0
	parks = 0
	upkeep = 0
	commercial_income = 0
	homes_with_park = 0
	community_squares = 0
	connected_home_cells.clear()
	park_served_cells.clear()
	connected_roads.clear()
	var tiles: Dictionary = {}
	var gardens: Array[Vector2i] = []
	for cell: DataStructure in map.structures:
		tiles[cell.position] = catalog[cell.structure]
		upkeep += catalog[cell.structure].upkeep
		if catalog[cell.structure].kind == ROAD:
			roads += 1
		elif catalog[cell.structure].kind == PARK:
			gardens.append(cell.position)
			parks += 1
	# The prototype's central access road is the entry to the city.
	var queue: Array[Vector2i] = []
	if tiles.has(Vector2i.ZERO) and tiles[Vector2i.ZERO].kind == ROAD:
		queue.append(Vector2i.ZERO)
		connected_roads[Vector2i.ZERO] = true
	var head: int = 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var neighbor: Vector2i = current + direction
			if not connected_roads.has(neighbor) and tiles.has(neighbor) and tiles[neighbor].kind == ROAD:
				connected_roads[neighbor] = true
				queue.append(neighbor)
	for cell: DataStructure in map.structures:
		var structure: Structure = catalog[cell.structure]
		if not _next_to_road(cell.position):
			continue
		match structure.kind:
			HOUSING:
				connected_houses += 1
				connected_home_cells.append(cell.position)
				housing_capacity += structure.capacity
				for garden: Vector2i in gardens:
					if park_covers(garden, cell.position):
						homes_with_park += 1
						park_served_cells.append(cell.position)
						break
			COMMERCE: commercial_income += structure.income
			POWER: power += structure.capacity
			WATER: water += structure.capacity
	for cell: DataStructure in map.structures:
		if catalog[cell.structure].resource_path.get_file().get_basename() != "pavement-fountain" or not _next_to_road(cell.position):
			continue
		for home: Vector2i in connected_home_cells:
			if park_covers(cell.position, home):
				community_squares += 1
				break
	tourism = _landmark_tourism(map, catalog)
	_park_coverage = float(homes_with_park) / maxf(1.0, connected_houses)
	target_population = mini(housing_capacity, mini(power, water))
	var coverage: float = minf(1.0, float(target_population) / maxf(1.0, housing_capacity))
	happiness = 100 if housing_capacity == 0 and map.population == 0 else roundi((70.0 + 25.0 * _park_coverage) * coverage)


func step(map: DataMap) -> bool:
	# Returns settlement, not quest completion. Scenario owns rewards.
	if map.population < target_population:
		map.population = mini(target_population, map.population + maxi(1, connected_houses))
	if map.population > target_population:
		map.shortage_seconds += 1
		if map.shortage_seconds > SERVICE_GRACE_SECONDS:
			map.population = maxi(target_population, map.population - maxi(1, ceili(map.population * 0.05)))
	else:
		map.shortage_seconds = 0
	map.peak_population = maxi(map.peak_population, map.population)
	map.cycle_seconds += 1
	if map.cycle_seconds >= 10:
		map.cycle_seconds = 0
		if not map.is_creative():
			map.cash = clampi(map.cash + revenue(map.population) - operating_cost(map), 0, 2000000000)
		return true
	return false


func revenue(population: int) -> int:
	var taxable := mini(population, FULL_TAX_RESIDENTS) * 0.5 + maxi(0, population - FULL_TAX_RESIDENTS) * 0.25
	return int(taxable * happiness / 100.0) + commercial_revenue(population) + tourism_revenue(population)


func recovery_reserve(map: DataMap) -> int:
	if map.is_creative() or map.population > 0 or map.peak_population < RECOVERY_PEAK:
		return 0
	var needed: int = _station_prices.get(POWER, 0) if power == 0 else 0
	if water == 0:
		needed += int(_station_prices.get(WATER, 0))
	return mini(map.cash, needed)


func operating_cost(map: DataMap) -> int:
	# Limit the debit only, never mint currency or modify construction/refund prices.
	var reserve := recovery_reserve(map)
	return mini(upkeep, map.cash - reserve) if reserve > 0 else upkeep


func commercial_revenue(population: int) -> int:
	# Shared city demand: adding shops cannot manufacture more customers.
	return mini(commercial_income, floori(mini(population, target_population) * 0.35))


func need(map: DataMap = null) -> String:
	if map != null and map.population > target_population:
		var remaining: int = maxi(0, SERVICE_GRACE_SECONDS - map.shortage_seconds)
		return "Thiếu đường/dịch vụ · Còn %d giây trước khi cư dân bắt đầu rời đi." % remaining if remaining > 0 else "Cư dân đang rời đi · Khôi phục đường, điện và nước."
	if connected_roads.is_empty():
		return "Cần nối đường vào thành phố."
	if housing_capacity == 0:
		return "Xây nhà cạnh đường vào để đón cư dân."
	if power == 0:
		return "Cần trạm điện cạnh đường đã nối."
	if water == 0:
		return "Cần trạm nước cạnh đường đã nối."
	if target_population < housing_capacity:
		return "Công suất điện hoặc nước chưa đủ cho tất cả nhà ở."
	return "Dịch vụ cơ bản đang hoạt động."


static func park_covers(garden: Vector2i, home: Vector2i) -> bool:
	return absi(garden.x - home.x) + absi(garden.y - home.y) <= PARK_RADIUS


func _next_to_road(position: Vector2i) -> bool:
	for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if connected_roads.has(position + direction):
			return true
	return false


# --- World landmarks ---------------------------------------------------------------
# Landmarks (structures/landmark-*) are parks (kind PARK) for nearby homes, so all park
# rules, previews and overlays apply unchanged. On top, each one next to a connected
# road brings visitors: its `income` is added to every budget cycle while the city has
# residents. Nothing here changes for cities without landmarks.

const LANDMARK_PREFIX: String = "landmark-"

## Tourism from reachable landmarks, per budget cycle (before the resident check).
var tourism: int = 0


static func is_landmark(structure: Structure) -> bool:
	return structure != null and structure.resource_path.get_file().begins_with(LANDMARK_PREFIX)


func tourism_revenue(population: int) -> int:
	return tourism if population > 0 else 0


func _landmark_tourism(map: DataMap, catalog: Array[Structure]) -> int:
	var total: int = 0
	for cell: DataStructure in map.structures:
		var structure: Structure = catalog[cell.structure]
		if is_landmark(structure) and structure.kind == PARK and _next_to_road(cell.position):
			total += maxi(0, structure.income)
	return total
