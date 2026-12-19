class_name CityStats
extends RefCounted
## "Thống kê": a small history of the city (population, money, happiness) sampled once
## per budget cycle into DataMap.history, a ring of the last LIMIT samples, plus a
## read-only breakdown of what the economy already computes. Never changes any rule.

const SAMPLE_SECONDS: int = 10
const LIMIT: int = 120
const FIELDS: int = 3
const POPULATION: int = 0
const CASH: int = 1
const HAPPINESS: int = 2
const MAXIMA: Array[int] = [100000, 2000000000, 100]


## Append one sample; the oldest falls off past LIMIT.
static func record(map: DataMap, economy: CityEconomy) -> void:
	var history: PackedInt32Array = map.history
	history.append(clampi(map.population, 0, MAXIMA[POPULATION]))
	history.append(clampi(map.cash, 0, MAXIMA[CASH]))
	history.append(clampi(economy.happiness, 0, MAXIMA[HAPPINESS]))
	if history.size() > LIMIT * FIELDS:
		history = history.slice(history.size() - LIMIT * FIELDS)
	map.history = history


static func samples(map: DataMap) -> int:
	return map.history.size() / FIELDS


static func series(map: DataMap, field: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for i: int in range(field, map.history.size(), FIELDS):
		values.append(float(map.history[i]))
	return values


## What the city needs now, as bars: label, current, capacity, colour and a short note.
static func needs(map: DataMap, economy: CityEconomy) -> Array[Dictionary]:
	var homes: int = economy.housing_capacity
	var rows: Array[Dictionary] = []
	rows.append({"name": "Chỗ ở", "icon": "home", "value": map.population, "limit": homes, "color": HUDTheme.WATER,
		"note": "%d / %d dân" % [map.population, homes]})
	rows.append({"name": "Điện", "icon": "power", "value": economy.power, "limit": homes, "color": HUDTheme.GOLD,
		"note": "%d / %d chỗ ở" % [mini(economy.power, homes), homes] if homes > 0 else "%d" % economy.power})
	rows.append({"name": "Nước", "icon": "water", "value": economy.water, "limit": homes, "color": Color("4f8fd6"),
		"note": "%d / %d chỗ ở" % [mini(economy.water, homes), homes] if homes > 0 else "%d" % economy.water})
	rows.append({"name": "Công viên", "icon": "park", "value": economy.homes_with_park, "limit": economy.connected_houses, "color": HUDTheme.GREEN,
		"note": "%d / %d nhà" % [economy.homes_with_park, economy.connected_houses]})
	# Shop demand is shared by the whole city: income beyond it is wasted.
	var demand: int = floori(mini(map.population, economy.target_population) * 0.35)
	rows.append({"name": "Cửa hàng", "icon": "shop", "value": economy.commercial_revenue(map.population), "limit": maxi(demand, economy.commercial_income), "color": Color("e58a7e"),
		"note": "Sức mua $%d · có $%d" % [demand, economy.commercial_income]})
	return rows


## Line + soft area chart with the latest value dotted. Draws nothing fancy: readable
## at iPhone size, no axes, the card around it carries the caption and number.
class Chart extends Control:
	var values := PackedFloat32Array()
	var tint: Color = HUDTheme.GREEN
	## Fixed range (happiness 0–100); otherwise the series' own min/max with headroom.
	var fixed_max: float = -1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(220, 76)

	func set_values(data: PackedFloat32Array) -> void:
		values = data
		queue_redraw()

	func _draw() -> void:
		var area := Rect2(Vector2(4, 6), size - Vector2(8, 12))
		draw_line(Vector2(area.position.x, area.end.y), area.end, Color(HUDTheme.LINE, 0.9), 2.0)
		if values.size() < 2:
			var font: Font = get_theme_default_font()
			draw_string(font, Vector2(area.position.x, area.get_center().y + 8), "Đang ghi số liệu…", HORIZONTAL_ALIGNMENT_LEFT, area.size.x, 21, HUDTheme.MUTED)
			if values.size() == 1:
				draw_circle(Vector2(area.end.x, area.end.y - area.size.y * 0.5), 5.0, tint)
			return
		var low: float = 0.0
		var high: float = fixed_max
		if high <= 0.0:
			low = values[0]
			high = values[0]
			for value: float in values:
				low = minf(low, value)
				high = maxf(high, value)
			var pad: float = maxf((high - low) * 0.15, 1.0)
			low = maxf(0.0, low - pad)
			high += pad
		var points := PackedVector2Array()
		for i: int in range(values.size()):
			var x: float = area.position.x + area.size.x * float(i) / float(values.size() - 1)
			var y: float = area.end.y - area.size.y * clampf((values[i] - low) / maxf(high - low, 0.001), 0.0, 1.0)
			points.append(Vector2(x, y))
		var fill := PackedVector2Array(points)
		fill.append(Vector2(area.end.x, area.end.y))
		fill.append(Vector2(area.position.x, area.end.y))
		draw_colored_polygon(fill, Color(tint, 0.16))
		draw_polyline(points, tint, 3.0, true)
		draw_circle(points[points.size() - 1], 6.0, HUDTheme.SURFACE)
		draw_circle(points[points.size() - 1], 4.0, tint)


## Thin capacity bar for the needs list: filled share, red when short.
class Meter extends Control:
	var ratio: float = 0.0
	var tint: Color = HUDTheme.GREEN

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(150, 14)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func show_ratio(value: float, color: Color) -> void:
		ratio = clampf(value, 0.0, 1.0)
		tint = color
		queue_redraw()

	func _draw() -> void:
		var bar := Rect2(Vector2(0, (size.y - 12.0) / 2.0), Vector2(size.x, 12.0))
		draw_style_box(HUDTheme.panel(Color("ece5d3"), 6, 0, false), bar)
		if ratio > 0.0:
			draw_style_box(HUDTheme.panel(tint, 6, 0, false), Rect2(bar.position, Vector2(maxf(bar.size.x * ratio, 12.0), bar.size.y)))
