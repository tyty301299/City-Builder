class_name InvestmentChecks
extends RefCounted
## Two deliberate builds from the same earned checkpoint, not human playtests.

const HOMES: Array[Vector2i] = [Vector2i(-2, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(2, -1)]
var _runner: Node
var _check: Callable
var _directory: String
var _spent: int = 0
var _refunds: int = 0
var _transactions_valid: bool = true
var _seconds: int = 0


func run(runner: Node) -> void:
	_runner = runner
	_check = runner.check
	_directory = ProjectSettings.globalize_path("res://build/test-data/investment-%d" % Time.get_ticks_usec())
	var game: Node3D = await _open("base")
	game._action("create_campaign")
	_dismiss(game)
	_road(game, Vector2i(-2, 0), Vector2i(2, 0))
	for point: Vector2i in HOMES:
		_place(game, "building-small-a", point)
	_place(game, "service-power", Vector2i(-1, 1))
	_place(game, "service-water", Vector2i(1, 1))
	_place(game, "grass-trees", Vector2i(0, -1))
	_place(game, "building-garage", Vector2i(-2, 1))
	var reached: bool = await _until(game, func() -> bool: return game.builder.map.completed_objectives.has("c1_neighborhood"), 180)
	_dismiss(game)
	_check.call(reached and game.builder.map.peak_population >= 50, "shared investment checkpoint earns fifty residents and chapter one through normal transactions and ticks")
	_check.call(_transactions_valid and _spent == 2700 and _refunds == 0, "shared checkpoint pays catalog prices without fabricated cash, population or rewards")
	var checkpoint: DataMap = game.builder.snapshot()
	var checkpoint_encoded: Dictionary = _encoded(game.builder)
	var base_seconds: int = _seconds
	_check.call(game.builder.save_city(true) == OK, "earned investment checkpoint saves through SaveStore")
	game.builder._dirty = false
	game.queue_free()
	await runner.get_tree().process_frame
	var reports: Array[Dictionary] = []
	for route: String in ["compact", "expanded"]:
		game = await _open(route)
		var b: Node3D = game.builder
		_check.call(SaveStore.write(b.save_path, checkpoint, b.structures) == OK, "%s receives a copy of the same earned checkpoint" % route)
		game._action("open_campaign")
		_dismiss(game)
		_check.call(_encoded(b) == checkpoint_encoded, "%s starts with identical money, cells, land, stories and campaign progress" % route)
		_spent = 0
		_refunds = 0
		_seconds = 0
		_transactions_valid = true
		if route == "compact":
			for point: Vector2i in HOMES:
				_upgrade(game, point)
			_check.call(b.economy.housing_capacity == 128 and b.map.plot_tier == 0 and b.map.peak_population < 100, "compact route first buys four B houses without bypassing the C unlock")
			var unlocked: bool = await _until(game, func() -> bool: return b.map.peak_population >= 100, 180)
			_check.call(unlocked, "compact route earns the hundred-resident upgrade gate by simulation")
			for point: Vector2i in HOMES:
				_upgrade(game, point)
		else:
			_dismiss(game)
			game._action("land")
			var before: Dictionary = _encoded(b)
			var plan: Dictionary = CityDevelopment.expansion_plan(b.map)
			game._action("confirm")
			_record(b, before, int(plan.cost))
			_check.call(b.map.plot_tier == 1 and int(plan.cost) == 1200, "expanded route purchases the twenty-four-cell plot at the earned fifty-resident gate")
			_road(game, Vector2i.ZERO, Vector2i(0, 9))
			for y: int in range(2, 10):
				_place(game, "building-small-a", Vector2i(1, y))
			_place(game, "building-small-a", Vector2i(-1, 2))
			for point: Vector2i in [Vector2i(2, 3), Vector2i(2, 6), Vector2i(0, 10)]:
				_place(game, "grass-trees", point)
		var ready: bool = await _until(game, func() -> bool: return b.map.completed_objectives.has("c3_stable"), 600)
		_check.call(ready, "%s reaches two hundred residents and the stable-town objective using its chosen investment route" % route)
		# Replace the original garden with the final fountain through sale/build.
		_dismiss(game)
		b.set_mode(b.Mode.DEMOLISH)
		b.selected_cell = Vector3i(0, 0, -1)
		b.has_selection = true
		var before: Dictionary = _encoded(b)
		game._action("confirm")
		_record(b, before, -BuildRules.refund(b.structures[_index(b, "grass-trees")].price))
		game._action("cancel")
		_place(game, "pavement-fountain", Vector2i(0, -1))
		_dismiss(game)
		var completion_seconds: int = _seconds
		var sustained: bool = true
		while _seconds < 900:
			_tick(game)
			sustained = sustained and b.map.population >= 200 and b.economy.happiness >= 80 and b.economy.revenue(b.map.population) >= b.economy.upkeep
			if _seconds % 30 == 0:
				await runner.get_tree().process_frame
		_dismiss(game)
		_check.call(_transactions_valid and b.map.cash >= 0, "%s pays every transaction once including the real garden refund" % route)
		_check.call(b.map.completed_objectives.size() == CityScenario.CAMPAIGN.objectives.size() and b.map.seen_stories.size() == CityScenario.CAMPAIGN.stories.size(), "%s completes all twelve goals and acknowledges all five stories" % route)
		_check.call(sustained, "%s sustains residents, happiness and a nonnegative operating balance from completion through nine hundred simulated seconds" % route)
		var state: DataMap = b.snapshot()
		var homes: Array[DataStructure] = []
		for cell: DataStructure in state.structures:
			if b.structures[cell.structure].kind == CityEconomy.HOUSING:
				homes.append(cell)
		_check.call(state.structures.all(func(cell: DataStructure) -> bool: return CityDevelopment.owns(state, cell.position)), "%s keeps every committed cell inside purchased land" % route)
		_check.call(bool(CityNeighborhood.report(state, b.economy, b.structures).complete), "%s also satisfies the optional three-home neighborhood project" % route)
		if route == "compact":
			_check.call(homes.size() == 4 and b.map.plot_tier == 0 and homes.all(func(cell: DataStructure) -> bool: return HOMES.has(cell.position) and b.structures[cell.structure].resource_path.ends_with("building-small-c.tres")), "compact result keeps four original footprints, upgrades to C and buys no land")
		else:
			_check.call(homes.size() == 13 and b.map.plot_tier == 1 and homes.all(func(cell: DataStructure) -> bool: return b.structures[cell.structure].resource_path.ends_with("building-small-a.tres")), "expanded result has thirteen A houses without any upgrade")
			_check.call(homes.any(func(cell: DataStructure) -> bool: return not CityDevelopment.bounds(0).has_point(cell.position)), "expanded route actually builds housing in the purchased ring")
		var final_state: Dictionary = _encoded(b)
		_check.call(b.save_city(true) == OK, "%s saves its final campaign through SaveStore" % route)
		var report: Dictionary = {"route": route, "starting_cash": checkpoint.cash,
			"branch_simulated_seconds": _seconds, "seconds_to_final_construction": completion_seconds,
			"cash": b.map.cash, "population": b.map.population, "housing_capacity": b.economy.housing_capacity,
			"homes": homes.size(), "cells": state.structures.size(), "plot_size": CityDevelopment.plot_size(b.map.plot_tier),
			"branch_spending": _spent, "branch_refunds": _refunds, "happiness": b.economy.happiness,
			"net_per_cycle": b.economy.revenue(b.map.population) - b.economy.upkeep,
			"completed_objectives": b.map.completed_objectives.duplicate(), "stories_seen": b.map.seen_stories.duplicate()}
		var path: String = b.save_path
		b._dirty = false
		game.queue_free()
		await runner.get_tree().process_frame
		game = await _open(route)
		game._action("open_campaign")
		b = game.builder
		_check.call(_encoded(b) == final_state, "%s fresh scene restores identical money, land, models and progress" % route)
		var cash: int = b.map.cash
		b._advance_progress(false)
		_check.call(b.map.cash == cash and b.map.completed_objectives.size() == 12 and not game._story_open, "%s reload does not replay completed rewards or stories" % route)
		var evidence_path: String = ProjectSettings.globalize_path("res://build/evidence/investment-qa")
		DirAccess.make_dir_recursive_absolute(evidence_path)
		_check.call(SaveStore.write(evidence_path.path_join(route + "-city.json"), b.snapshot(), b.structures) == OK, "%s writes a replayable evidence city without transient state" % route)
		report["save_path"] = path
		reports.append(report)
		b._dirty = false
		game.queue_free()
		await runner.get_tree().process_frame
	_check.call(reports[0].homes != reports[1].homes and reports[0].plot_size != reports[1].plot_size and reports[0].branch_spending != reports[1].branch_spending, "two valid campaign solutions have different footprints, purchased land and investment cost")
	var evidence := FileAccess.open("res://build/evidence/investment-qa/comparison.json", FileAccess.WRITE)
	evidence.store_string(JSON.stringify({"game_version": ProjectSettings.get_setting("application/config/version"),
		"human_playtest": false, "construction_time_simulated": false, "shared_base_seconds": base_seconds,
		"shared_checkpoint": checkpoint_encoded, "routes": reports}, "\t") + "\n")
	evidence.close()


func _open(folder: String) -> Node3D:
	var game := preload("res://scenes/main.tscn").instantiate()
	game.get_node("Builder").save_path = _directory.path_join(folder).path_join("city-v1.json")
	_runner.add_child(game)
	await _runner.get_tree().process_frame
	game.builder.set_process(false)
	game.builder.life.set_process(false)
	game.builder.life.traffic.set_process(false)
	return game


func _place(game: Node3D, id: String, point: Vector2i) -> void:
	_dismiss(game)
	var b: Node3D = game.builder
	var before: Dictionary = _encoded(b)
	var item: int = _index(b, id)
	b.show_suggestion(item, point)
	_transactions_valid = _transactions_valid and b.selection_error().is_empty()
	game._action("confirm")
	_record(b, before, b.structures[item].price)
	_transactions_valid = _transactions_valid and b.gridmap.get_cell_item(Vector3i(point.x, 0, point.y)) == item
	game._action("cancel")


func _road(game: Node3D, start: Vector2i, finish: Vector2i) -> void:
	_dismiss(game)
	var b: Node3D = game.builder
	var before: Dictionary = _encoded(b)
	b.begin_road()
	b.preview_road(start, finish)
	var plan: Dictionary = b.road_plan()
	_transactions_valid = _transactions_valid and b.selection_error().is_empty()
	game._action("confirm")
	_record(b, before, int(plan.cost))
	game._action("cancel")


func _upgrade(game: Node3D, point: Vector2i) -> void:
	_dismiss(game)
	var b: Node3D = game.builder
	b.set_mode(b.Mode.VIEW)
	b.selected_cell = Vector3i(point.x, 0, point.y)
	b.has_selection = true
	var before: Dictionary = _encoded(b)
	game._action("upgrade")
	var plan: Dictionary = b.upgrade_plan()
	_transactions_valid = _transactions_valid and b.selection_error().is_empty()
	game._action("confirm")
	_record(b, before, int(plan.cost))
	game._action("cancel")


func _record(builder: Node3D, before: Dictionary, price: int) -> void:
	var rewards: int = 0
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		if builder.map.completed_objectives.has(str(objective.id)) and not before.completed_objectives.has(str(objective.id)):
			rewards += int(objective.reward)
	_transactions_valid = _transactions_valid and builder.map.cash == int(before.cash) - price + rewards
	if price >= 0:
		_spent += price
	else:
		_refunds -= price


func _tick(game: Node3D) -> void:
	_dismiss(game)
	game.builder._process(1.0)
	_seconds += 1


func _until(game: Node3D, condition: Callable, limit: int) -> bool:
	for second: int in range(limit):
		if bool(condition.call()):
			return true
		_tick(game)
		if second % 30 == 0:
			await _runner.get_tree().process_frame
	return bool(condition.call())


func _dismiss(game: Node3D) -> void:
	while game._story_open:
		game._action("story_continue")


func _index(builder: Node3D, id: String) -> int:
	for i: int in range(builder.structures.size()):
		if builder.structures[i].resource_path.get_file().get_basename() == id:
			return i
	return -1


func _encoded(builder: Node3D) -> Dictionary:
	var state: Dictionary = SaveStore.encode(builder.snapshot(), builder.structures)
	state.cells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x < b.x if a.x != b.x else a.z < b.z)
	return state
