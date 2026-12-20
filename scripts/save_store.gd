class_name SaveStore
extends RefCounted
## Validate into a new map first; never discard the live city on read failure.

const VERSION: int = 6


static func encode(map: DataMap, catalog: Array[Structure]) -> Dictionary:
	var cells: Array[Dictionary] = []
	for cell: DataStructure in map.structures:
		if cell.structure < 0 or cell.structure >= catalog.size():
			return {}
		cells.append({"x": cell.position.x, "z": cell.position.y,
			"orientation": cell.orientation,
			"id": catalog[cell.structure].resource_path.get_file().get_basename()})
	return {"schema_version": VERSION, "play_mode": map.play_mode, "plot_tier": map.plot_tier, "cash": map.cash, "cells": cells,
		"population": map.population, "peak_population": map.peak_population,
		"cycle_seconds": map.cycle_seconds,
		"completed_objectives": map.completed_objectives.duplicate(),
		"city_medals": map.city_medals,
		"seen_stories": map.seen_stories.duplicate(),
		"stable_cycles": map.stable_cycles, "shortage_seconds": map.shortage_seconds,
		"water_level": snappedf(map.water_level, 0.01),
		"terrain": CityTerrain.encode_heights(map.terrain_heights),
		"decorations": CityDecorations.encode(_kept_decorations(map)),
		"history": Array(map.history)}


static func decode(value: Variant, catalog: Array[Structure]) -> DataMap:
	if not value is Dictionary:
		return null
	var document: Dictionary = value
	if not _integer(document.get("schema_version"), 1, VERSION) or not _integer(document.get("cash"), 0, 2000000000):
		return null
	if not document.get("cells") is Array:
		return null
	var cells: Array = document["cells"]
	if cells.size() > 1024:
		return null
	var ids: Dictionary = {}
	for i: int in range(catalog.size()):
		ids[catalog[i].resource_path.get_file().get_basename()] = i
	var occupied: Dictionary = {}
	var result := DataMap.new()
	if int(document["schema_version"]) >= 3:
		if not document.get("play_mode") is String or not CitySlots.MODES.has(document["play_mode"]):
			return null
		result.play_mode = str(document["play_mode"])
	if int(document["schema_version"]) >= 4:
		if not _integer(document.get("plot_tier"), 0, CityDevelopment.max_tier()):
			return null
		result.plot_tier = int(document["plot_tier"])
		if result.is_creative() and result.plot_tier != CityDevelopment.max_tier():
			return null
	result.cash = int(document["cash"])
	for field: String in ["population", "peak_population", "cycle_seconds"]:
		var maximum: int = 9 if field == "cycle_seconds" else 100000
		if not _integer(document.get(field, 0), 0, maximum):
			return null
		result.set(field, int(document.get(field, 0)))
	if int(document["schema_version"]) == 1:
		if not _integer(document.get("quest_step", 0), 0, 7):
			return null
		# Credit old milestones without paying again or replaying old chapters.
		var credited: int = [0, 1, 2, 4, 5, 6, 9, 12][int(document.get("quest_step", 0))]
		for i: int in range(credited):
			result.completed_objectives.append(str(CityScenario.CAMPAIGN.objectives[i].id))
		for story: Dictionary in CityScenario.CAMPAIGN.stories:
			if str(story.after).is_empty() or result.completed_objectives.has(str(story.after)):
				result.seen_stories.append(str(story.id))
	else:
		if not _read_progress(document, result):
			return null
	if result.is_creative() and (not result.completed_objectives.is_empty() or not result.seen_stories.is_empty()):
		return null
	if not _integer(document.get("city_medals", 0), 0, CityScenario.MEDALS.size()):
		return null
	result.city_medals = int(document.get("city_medals", 0))
	if result.city_medals > 0 and (result.is_creative() or not CityScenario.current(result).is_empty()):
		return null
	result.peak_population = maxi(result.peak_population, result.population)
	if int(document["schema_version"]) >= 5 and not _read_terrain(document, result):
		return null
	for entry: Variant in cells:
		if not entry is Dictionary:
			return null
		if not _integer(entry.get("x"), BuildRules.MIN_CELL, BuildRules.MAX_CELL):
			return null
		if not _integer(entry.get("z"), BuildRules.MIN_CELL, BuildRules.MAX_CELL):
			return null
		if not _integer(entry.get("orientation"), 0, 23) or not ids.has(entry.get("id")):
			return null
		var position := Vector2i(int(entry["x"]), int(entry["z"]))
		if not CityDevelopment.owns(result, position):
			return null
		if occupied.has(position):
			return null
		occupied[position] = true
		var cell := DataStructure.new()
		cell.position = position
		cell.orientation = int(entry["orientation"])
		cell.structure = ids[entry["id"]]
		cell.structure_id = entry["id"]
		result.structures.append(cell)
	if int(document["schema_version"]) >= 6 and (not _read_decorations(document, result, occupied) or not _read_history(document, result)):
		return null
	return result


static func _read_progress(document: Dictionary, result: DataMap) -> bool:
	var completed: Variant = document.get("completed_objectives")
	var seen: Variant = document.get("seen_stories")
	if not completed is Array or not seen is Array:
		return false
	if completed.size() > CityScenario.CAMPAIGN.objectives.size() or seen.size() > CityScenario.CAMPAIGN.stories.size():
		return false
	for i: int in range(completed.size()):
		if not completed[i] is String or completed[i] != str(CityScenario.CAMPAIGN.objectives[i].id):
			return false
		result.completed_objectives.append(completed[i])
	var allowed: Array[String] = []
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		if str(story.after).is_empty() or result.completed_objectives.has(str(story.after)):
			allowed.append(str(story.id))
	for id: Variant in seen:
		if not id is String or not allowed.has(id) or result.seen_stories.has(id):
			return false
		result.seen_stories.append(id)
	if not _integer(document.get("stable_cycles"), 0, CityScenario.STABLE_CYCLES):
		return false
	if not _integer(document.get("shortage_seconds"), 0, 86400):
		return false
	result.stable_cycles = int(document["stable_cycles"])
	result.shortage_seconds = int(document["shortage_seconds"])
	return true


static func write(path: String, map: DataMap, catalog: Array[Structure]) -> Error:
	var document: Dictionary = encode(map, catalog)
	if decode(document, catalog) == null:
		return ERR_INVALID_DATA
	for existing_path: String in [path, path + ".bak"]:
		var existing: DataMap = read_file(existing_path, catalog)
		if existing != null and existing.play_mode != map.play_mode:
			return ERR_INVALID_DATA
	var error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if error != OK:
		return error
	var temporary: String = path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(document))
	file.flush()
	error = file.get_error()
	file.close()
	if error != OK:
		return error
	if read_file(temporary, catalog) == null:
		return ERR_FILE_CORRUPT
	if FileAccess.file_exists(path) and read_file(path, catalog) != null:
		error = DirAccess.copy_absolute(path, path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(temporary, path)


static func read_file(path: String, catalog: Array[Structure], expected_mode: String = "") -> DataMap:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 2097152:
		return null
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return null
	var result: DataMap = decode(parser.data, catalog)
	if result != null and not expected_mode.is_empty() and result.play_mode != expected_mode:
		return null
	return result


## Saves before v5 have no terrain: they load as flat land with the default water.
static func _read_terrain(document: Dictionary, result: DataMap) -> bool:
	var level: Variant = document.get("water_level", CityTerrain.DEFAULT_WATER)
	if not (level is int or level is float) or not is_finite(float(level)) or float(level) < CityTerrain.MIN_WATER or float(level) > CityTerrain.MAX_WATER:
		return false
	result.water_level = float(level)
	var text: Variant = document.get("terrain", "")
	if not text is String:
		return false
	if not str(text).is_empty():
		result.terrain_heights = CityTerrain.decode_heights(str(text))
		if result.terrain_heights.is_empty():
			return false
	return true


## Only decorations on free owned land are written (building clears its cell anyway).
static func _kept_decorations(map: DataMap) -> PackedByteArray:
	var built: Dictionary = {}
	for cell: DataStructure in map.structures:
		built[cell.position] = true
	var kept := PackedByteArray()
	var bytes: PackedByteArray = map.decorations
	for offset: int in range(0, bytes.size() - CityDecorations.RECORD + 1, CityDecorations.RECORD):
		var point: Vector2 = CityDecorations.record_point(bytes, offset)
		var cell := Vector2i(roundi(point.x), roundi(point.y))
		if bytes[offset + 4] < CityDecorations.KIND_COUNT and not built.has(cell) and CityDevelopment.owns(map, cell):
			kept.append_array(bytes.slice(offset, offset + CityDecorations.RECORD))
		if kept.size() >= CityDecorations.CAP * CityDecorations.RECORD:
			break
	return kept


## v6: painted decorations, each on free land inside the owned plot.
static func _read_decorations(document: Dictionary, result: DataMap, occupied: Dictionary) -> bool:
	var bytes: Variant = CityDecorations.decode(document.get("decorations"))
	if not bytes is PackedByteArray:
		return false
	for offset: int in range(0, (bytes as PackedByteArray).size(), CityDecorations.RECORD):
		var point: Vector2 = CityDecorations.record_point(bytes, offset)
		var cell := Vector2i(roundi(point.x), roundi(point.y))
		if occupied.has(cell) or not CityDevelopment.owns(result, cell):
			return false
	result.decorations = bytes
	return true


## v6: stats samples, whole triples within each value's range.
static func _read_history(document: Dictionary, result: DataMap) -> bool:
	var values: Variant = document.get("history")
	if not values is Array or (values as Array).size() > CityStats.LIMIT * CityStats.FIELDS or (values as Array).size() % CityStats.FIELDS != 0:
		return false
	var history := PackedInt32Array()
	for i: int in range((values as Array).size()):
		if not _integer(values[i], 0, CityStats.MAXIMA[i % CityStats.FIELDS]):
			return false
		history.append(int(values[i]))
	result.history = history
	return true


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	if not (value is int or value is float):
		return false
	return is_finite(float(value)) and float(value) == floor(float(value)) and value >= minimum and value <= maximum
