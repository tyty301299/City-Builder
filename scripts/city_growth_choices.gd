class_name CityGrowthChoices
extends RefCounted
## Read-only alternatives for housing goals. Existing builder previews own buying.


static func options(state: DataMap, economy: CityEconomy, catalog: Array[Structure]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var rule: String = str(CityScenario.current(state).get("rule", ""))
	if state.is_creative() or rule not in ["neighbors", "neighborhood", "district", "capacity", "town"]:
		return result
	var goal: int = 20 if rule == "neighbors" else (50 if rule == "neighborhood" else (100 if rule == "district" else 200))
	if economy.housing_capacity >= goal or economy.target_population < economy.housing_capacity:
		return result
	var suggestion: Dictionary = CityGuide.suggest(state, economy, catalog)
	if suggestion.has("index") and catalog[int(suggestion.index)].kind == CityEconomy.HOUSING:
		var item: Structure = catalog[int(suggestion.index)]
		result.append({"kind": "build", "index": suggestion.index, "cell": suggestion.cell,
			"target_id": item.resource_path.get_file().get_basename(), "cost": item.price,
			"added_capacity": item.capacity, "added_upkeep": item.upkeep})
	var indices: Dictionary = {}
	for i: int in range(catalog.size()):
		indices[catalog[i].resource_path.get_file().get_basename()] = i
	var best: DataStructure
	var best_price: int = 2147483647
	for cell: DataStructure in state.structures:
		var source: Structure = catalog[cell.structure]
		if source.kind != CityEconomy.HOUSING or not indices.has(source.upgrade_id) or not economy.connected_home_cells.has(cell.position):
			continue
		var target: Structure = catalog[int(indices[source.upgrade_id])]
		var price: int = target.price - source.price
		if target.kind != CityEconomy.HOUSING or target.unlock_population > state.peak_population or target.capacity <= source.capacity or price < 0:
			continue
		if best == null or price < best_price or (price == best_price and _before(cell.position, best.position)):
			best = cell
			best_price = price
	if best != null:
		var plan: Dictionary = CityDevelopment.upgrade_plan(state, catalog, best.position)
		if int(plan.target) >= 0:
			result.append({"kind": "upgrade", "cell": best.position, "source": best.structure,
				"target": plan.target, "orientation": plan.orientation, "source_id": catalog[best.structure].resource_path.get_file().get_basename(),
				"target_id": catalog[int(plan.target)].resource_path.get_file().get_basename(), "cost": plan.cost,
				"added_capacity": int(plan.new_capacity) - int(plan.old_capacity),
				"added_upkeep": int(plan.new_upkeep) - int(plan.old_upkeep)})
	var land: Dictionary = CityDevelopment.expansion_plan(state)
	if int(land.added_cells) > 0 and state.peak_population >= int(land.required_population):
		result.append({"kind": "land", "cost": land.cost, "old_size": land.old_size,
			"new_size": land.new_size, "added_cells": land.added_cells})
	return result


static func _before(a: Vector2i, b: Vector2i) -> bool:
	return a.x < b.x if a.x != b.x else a.y < b.y
