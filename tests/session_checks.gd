class_name SessionChecks
extends RefCounted
## Fifteen minutes of simulated time, not a fifteen-minute human playtest.

var _runner: Node
var _check: Callable
var _directory: String
var _evidence_dir: String


func run(runner: Node, output_root: String = "res://build") -> void:
	_runner = runner
	_check = runner.check
	_directory = ProjectSettings.globalize_path(output_root.path_join("test-data/session-%d" % Time.get_ticks_usec()))
	_evidence_dir = output_root.path_join("evidence/qa-stage-f")
	var game: Node3D = await _open_game("interruptions")
	game._action("create_sandbox")
	var b: Node3D = game.builder
	var before: Dictionary = _state(b)
	for mode: int in [b.Mode.BUILD, b.Mode.DEMOLISH]:
		for interruption: String in ["menu", "background", "back"]:
			if mode == b.Mode.BUILD:
				b.select_structure(7)
				b.selected_cell = Vector3i(0, 0, -1)
			else:
				b.set_mode(b.Mode.DEMOLISH)
				b.selected_cell = Vector3i(1, 0, 0)
			b.has_selection = true
			b.selection_changed.emit()
			game.view.gesture.press(0, Vector2(200, 180))
			if interruption == "menu":
				game._open_menu()
			elif interruption == "back":
				game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			else:
				game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
				b._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			_check.call(b.mode == b.Mode.VIEW and not b.has_selection and not b.selector.visible, "mode %d cancels its unconfirmed selection on %s" % [mode, interruption])
			_check.call(_state(b) == before and game.view.gesture.points.is_empty(), "mode %d interruption %s preserves the city and clears accepted pointers" % [mode, interruption])
			if interruption == "background":
				game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			else:
				game._start()
			b.simulation_enabled = false
	game.queue_free()
	await runner.get_tree().process_frame
	await _campaign_session()


func _campaign_session() -> void:
	var game: Node3D = await _open_game("campaign")
	game._action("create_campaign")
	var b: Node3D = game.builder
	var safe: bool = true
	var checkpoints: int = 0
	var stories: int = 0
	for second: int in range(900):
		while game._story_open:
			game._action("story_continue")
			stories += 1
		if second % 3 == 0 and not CityScenario.current(b.map).is_empty():
			game._action("mission")
			if game.hud._growth_panel.visible:
				game._action("growth_build" if game.hud._growth_panel.buttons.build.visible else "growth_upgrade")
			if b.mode in [b.Mode.BUILD, b.Mode.ROAD, b.Mode.UPGRADE] and b.selection_error().is_empty():
				game._action("confirm")
				b.cancel_selection()
		b._process(1.0)
		for frame: int in range(10):
			b.life._process(0.1)
			b.life.traffic._process(0.1)
		safe = safe and b.map.cash >= 0 and b.life.traffic.cars.size() <= CityTraffic.MAX_CARS and b.life.walkers.size() <= CityLife.MAX_RESIDENTS
		if second in [120, 480, 780]:
			var before: Dictionary = _state(b)
			game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			b._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			b._process(120.0)
			_check.call(_state(b) == before and not b.simulation_enabled and not b.life.traffic.active, "campaign background at simulated second %d adds no time, money or traffic" % second)
			_check.call(_state_from_file(b.save_path, b.structures) == before, "background at second %d saves exactly the committed state" % second)
			game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		if second in [225, 450, 675]:
			var before: Dictionary = _state(b)
			_check.call(b.save_city(true) == OK, "session checkpoint saves at simulated second %d" % second)
			game._open_menu()
			game.queue_free()
			await _runner.get_tree().process_frame
			game = await _open_game("campaign")
			game._action("open_campaign")
			b = game.builder
			_check.call(_state(b) == before, "fresh scene resumes identical city and rewards at second %d" % second)
			checkpoints += 1
		if second == 300:
			var campaign: Dictionary = _state(b)
			game._open_menu()
			game._action("create_sandbox")
			b.select_structure(10)
			b.selected_cell = Vector3i(0, 0, -1)
			b.has_selection = true
			b.confirm_selection()
			b.cancel_selection()
			var creative: Dictionary = _state(b)
			game._open_menu()
			game._action("open_campaign")
			_check.call(_state(b) == campaign and _state_from_file(game._slots.path_for("sandbox"), b.structures) == creative, "mid-session Sandbox edits cannot change the campaign snapshot")
		if second == 600:
			var before: Dictionary = _state(b)
			_check.call(b.save_city(true) == OK and b.save_city(true) == OK, "recovery checkpoint keeps a valid latest backup")
			var broken := FileAccess.open(b.save_path, FileAccess.WRITE)
			broken.store_string("{interrupted-write")
			broken.close()
			game._open_menu()
			game._action("open_campaign")
			_check.call(_state(b) == before, "corrupt primary recovers the exact campaign backup mid-session")
		if second % 30 == 0:
			await _runner.get_tree().process_frame
	while game._story_open:
		game._action("story_continue")
		stories += 1
	_check.call(safe, "900 simulated seconds never overspend or exceed visual actor caps")
	_check.call(b.map.completed_objectives.size() == CityScenario.CAMPAIGN.objectives.size() and b.map.population >= 200, "fresh campaign reaches all twelve goals and at least two hundred residents in the simulated session")
	_check.call(b.economy.revenue(b.map.population) >= b.economy.upkeep and b.economy.happiness >= 80, "completed session remains solvent with quality of life intact")
	_check.call(stories == CityScenario.CAMPAIGN.stories.size() and checkpoints == 3, "all five stories appear once despite three fresh-scene resumes")
	_check.call(b.snapshot().structures.all(func(cell: DataStructure) -> bool: return CityDevelopment.owns(b.map, cell.position)), "the full guided session respects actual owned land")
	_check.call(b.save_city(true) == OK and _state_from_file(b.save_path, b.structures) == _state(b), "final fifteen-minute simulation saves without transient UI or actor state")
	var evidence: Dictionary = {"simulated_seconds": 900, "human_playtest": false, "fresh_scene_resumes": checkpoints, "stories_seen": stories, "population": b.map.population, "cash": b.map.cash, "completed_objectives": b.map.completed_objectives, "cells": b.gridmap.get_used_cells().size(), "plot_tier": b.map.plot_tier, "cars": b.life.traffic.cars.size(), "walkers": b.life.walkers.size()}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_evidence_dir))
	var report := FileAccess.open(_evidence_dir.path_join("simulated-session.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(evidence, "\t"))
	report.close()
	b._dirty = false
	game.queue_free()
	await _runner.get_tree().process_frame


func _open_game(folder: String) -> Node3D:
	var game := preload("res://scenes/main.tscn").instantiate()
	game.get_node("Builder").save_path = _directory.path_join(folder).path_join("city-v1.json")
	_runner.add_child(game)
	await _runner.get_tree().process_frame
	game.builder.set_process(false)
	game.builder.life.set_process(false)
	game.builder.life.traffic.set_process(false)
	return game


func _state(builder: Node3D) -> Dictionary:
	return _normalized(SaveStore.encode(builder.snapshot(), builder.structures))


func _state_from_file(path: String, catalog: Array[Structure]) -> Dictionary:
	var map: DataMap = SaveStore.read_file(path, catalog)
	return _normalized(SaveStore.encode(map, catalog)) if map != null else {}


func _normalized(state: Dictionary) -> Dictionary:
	state.cells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x < b.x if a.x != b.x else a.z < b.z)
	return state
