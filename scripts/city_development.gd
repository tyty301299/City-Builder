class_name CityDevelopment
extends RefCounted
## Read-only proposals. Builder rechecks them before changing money or cells.

const CONFIG: CityDevelopmentConfig = preload("res://content/development.tres")


static func max_tier() -> int:
	return CONFIG.plot_sizes.size() - 1


static func plot_size(tier: int) -> int:
	return CONFIG.plot_sizes[tier] if tier >= 0 and tier <= max_tier() else 0


static func bounds(tier: int) -> Rect2i:
	var size: int = plot_size(tier)
	return Rect2i(Vector2i(-size / 2, -size / 2), Vector2i(size, size))


static func owns(state: DataMap, cell: Vector2i) -> bool:
	return BuildRules.contains(cell) and bounds(state.plot_tier).has_point(cell)


static func expansion_plan(state: DataMap) -> Dictionary:
	var plan: Dictionary = {"error": "", "tier": state.plot_tier, "next_tier": state.plot_tier, "old_size": plot_size(state.plot_tier), "new_size": plot_size(state.plot_tier), "cost": 0, "required_population": 0, "added_cells": 0}
	if state.plot_tier < 0 or state.plot_tier > max_tier():
		plan.error = "Khu đất hiện tại không hợp lệ."
		return plan
	if state.plot_tier == max_tier():
		plan.error = "Toàn bộ khu đất 32 × 32 đã được mở."
		return plan
	plan.next_tier = state.plot_tier + 1
	plan.new_size = plot_size(int(plan.next_tier))
	plan.added_cells = int(plan.new_size) * int(plan.new_size) - int(plan.old_size) * int(plan.old_size)
	plan.cost = 0 if state.is_creative() else CONFIG.plot_prices[state.plot_tier]
	plan.required_population = 0 if state.is_creative() else CONFIG.plot_population[state.plot_tier]
	if state.peak_population < int(plan.required_population):
		plan.error = "Mở khi thành phố từng đạt %d cư dân." % plan.required_population
	elif state.cash < int(plan.cost):
		plan.error = "Chưa đủ tiền mở đất · Cần $%d." % plan.cost
	return plan


static func upgrade_plan(state: DataMap, catalog: Array[Structure], cell: Vector2i) -> Dictionary:
	var plan: Dictionary = {"error": "", "source": -1, "target": -1, "orientation": 0, "cost": 0, "old_capacity": 0, "new_capacity": 0, "old_upkeep": 0, "new_upkeep": 0, "served_capacity": 0, "housing_capacity": 0, "connected": false}
	var entry: DataStructure
	for candidate: DataStructure in state.structures:
		if candidate.position == cell:
			entry = candidate
			break
	if entry == null or entry.structure < 0 or entry.structure >= catalog.size():
		plan.error = "Chọn căn nhà muốn nâng cấp."
		return plan
	plan.source = entry.structure
	plan.orientation = entry.orientation
	var source: Structure = catalog[entry.structure]
	if source.kind != CityEconomy.HOUSING or source.upgrade_id.is_empty():
		plan.error = "Căn nhà này đã ở mẫu cao nhất." if source.kind == CityEconomy.HOUSING else "Công trình này chưa có nâng cấp."
		return plan
	for i: int in range(catalog.size()):
		if catalog[i].resource_path.get_file().get_basename() == source.upgrade_id:
			plan.target = i
			break
	if int(plan.target) < 0:
		plan.error = "Chưa có mẫu nhà nâng cấp."
		return plan
	var target: Structure = catalog[int(plan.target)]
	if target.kind != CityEconomy.HOUSING or target.capacity <= source.capacity or target.price < source.price:
		plan.target = -1
		plan.error = "Mẫu nâng cấp không hợp lệ."
		return plan
	plan.old_capacity = source.capacity
	plan.new_capacity = target.capacity
	plan.old_upkeep = source.upkeep
	plan.new_upkeep = target.upkeep
	plan.cost = 0 if state.is_creative() else target.price - source.price
	var projected := DataMap.new()
	state.copy_progress_to(projected)
	for original: DataStructure in state.structures:
		var copy := original.duplicate() as DataStructure
		if copy.position == cell:
			copy.structure = int(plan.target)
		projected.structures.append(copy)
	var economy := CityEconomy.new()
	economy.rebuild(projected, catalog)
	plan.served_capacity = economy.target_population
	plan.housing_capacity = economy.housing_capacity
	plan.connected = economy._next_to_road(cell)
	if not owns(state, cell):
		plan.error = "Ô đất này chưa được mở."
	elif not state.is_creative() and state.peak_population < target.unlock_population:
		plan.error = "Mẫu nhà tiếp theo mở từ %d cư dân." % target.unlock_population
	elif state.cash < int(plan.cost):
		plan.error = "Chưa đủ tiền nâng cấp · Cần $%d." % plan.cost
	return plan
