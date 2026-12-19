class_name InteractionChecks
extends RefCounted

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/interactions-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await runner.get_tree().process_frame
	b.set_process(false)
	b.life.set_process(false)
	b.life.traffic.set_process(false)
	game._action("create_showcase")
	game._action("create_sandbox")
	await _confirmation(game, runner)
	game._open_menu()
	game._action("open_sandbox")
	await _mixed_touches(game, runner)
	_ios_foreground(game)
	_load_resume(game)
	_full_plot(game)
	_periodic_saves(b)
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await runner.get_tree().process_frame


func _periodic_saves(b: Node3D) -> void:
	var path: String = b.save_path
	b.map.cycle_seconds = 2
	b._dirty = true
	b._periodic_save()
	_check.call(b._writer != null and not b._dirty, "periodic save starts off the main thread")
	b.map.cycle_seconds = 3
	b._dirty = true
	b._finish_write()
	var first := SaveStore.read_file(path, b.structures, "sandbox")
	_check.call(first != null and first.cycle_seconds == 2 and first.structures.size() == 1024 and b._dirty, "pending checkpoint is immutable and preserves newer edits")
	b._periodic_save()
	_check.call(b.load_city() and b.map.cycle_seconds == 3 and b._writer == null, "load joins the pending writer before reading the slot")
	var backup := SaveStore.read_file(path + ".bak", b.structures, "sandbox")
	_check.call(backup != null and backup.cycle_seconds == 2, "periodic saves retain the last valid backup")
	b.save_path = path.path_join("impossible.json")
	b._periodic_save(true)
	b._finish_write()
	_check.call(b._dirty, "failed checkpoint leaves unsaved state dirty")
	b.save_path = path
	b._periodic_save()
	_check.call(b.switch_city("showcase", path.get_base_dir().path_join("city-showcase-v1.json"), true) and b._writer == null, "switch waits for pending retry before reusing the builder")


func _confirmation(game: Node3D, runner: Node) -> void:
	var b: Node3D = game.builder
	var hud: CanvasLayer = game.hud
	var showcase_path: String = game._slots.path_for("showcase")
	var original_showcase: String = FileAccess.get_file_as_string(showcase_path)
	b.map.cycle_seconds = 9
	var before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	b.select_structure(7)
	b.selected_cell = Vector3i(0, 0, -1)
	b.has_selection = true
	b.selection_changed.emit()
	game.view.gesture.press(0, Vector2(300, 300))
	game._action("sample")
	_check.call(hud._dialog.visible and not b.simulation_enabled and not b.input_enabled and not game.view.input_enabled and not b.life.active, "reset confirmation pauses the active city and world input")
	_check.call(b.mode == b.Mode.VIEW and not b.has_selection and game.view.gesture.points.is_empty(), "opening confirmation discards the previous build preview and pointers")
	b._process(1.0)
	_check.call(SaveStore.encode(b.snapshot(), b.structures) == before, "no settlement or population tick occurs behind reset confirmation")
	game._action("land")
	_check.call(b.mode == b.Mode.VIEW, "queued HUD actions cannot start another tool behind confirmation")
	hud._dialog.get_cancel_button().pressed.emit()
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	b.cancel_selection()
	_check.call(hud._pending_action.is_empty() and b.input_enabled and b.simulation_enabled, "canceling confirmation clears its destructive intent and resumes the city")
	_check.call(FileAccess.get_file_as_string(showcase_path) == original_showcase, "canceling does not replace the existing target save")
	game._action("sample")
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check.call(not hud._dialog.visible and hud._pending_action.is_empty(), "background closes and cancels a pending reset confirmation")
	hud._dialog.hide()
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	game._action("sample")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_check.call(not hud._dialog.visible and not game._menu_open and hud._pending_action.is_empty(), "Android Back dismisses the top confirmation before opening the pause menu")
	hud._dialog.hide()
	game._start()
	game._action("sample")
	hud.select_play_mode("campaign")
	hud._dialog.get_ok_button().pressed.emit()
	_check.call(b.active_slot == "showcase" and not hud._dialog.visible and hud._pending_action.is_empty(), "confirmation commits the captured target once and closes the modal")
	var committed_id: int = b.map.get_instance_id()
	hud._dialog.confirmed.emit()
	_check.call(b.map.get_instance_id() == committed_id, "a repeated confirmed signal cannot create the city twice")
	hud._dialog.hide()
	await runner.get_tree().process_frame


func _mixed_touches(game: Node3D, runner: Node) -> void:
	var view: Node3D = game.view
	var b: Node3D = game.builder
	var taps: Array[Vector2] = []
	var receive: Callable = func(point: Vector2) -> void: taps.append(point)
	view.world_tapped.connect(receive)
	var world := Vector2(700, 350)
	var ui := Vector2(30, 30)
	view.reset_gestures()
	_touch(view, 0, world, true, true)
	_touch(view, 1, ui, true, false)
	var camera_before: Vector3 = view.camera_position
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = world + Vector2(90, 0)
	view._unhandled_input(drag)
	_check.call(view.camera_position == camera_before, "a second finger over UI cannot turn the world finger into a camera drag")
	_touch(view, 1, ui, false, false)
	_touch(view, 0, world, false, true)
	_check.call(taps.is_empty(), "a gesture spanning UI and world cannot finish as a world tap")
	taps.clear()
	view.reset_gestures()
	_touch(view, 0, world, true, true)
	_touch(view, 1, ui, true, false)
	_touch(view, 1, ui, false, false)
	_touch(view, 0, world, false, true)
	_check.call(taps.is_empty(), "a stationary world-first mixed gesture cannot select the world")
	taps.clear()
	view.reset_gestures()
	b.begin_road()
	_touch(view, 0, world, true, true)
	_touch(view, 1, ui, true, false)
	_check.call(view._drawing_pointer == -2 and b.road_cells.is_empty(), "second finger over UI cancels an in-progress road stroke")
	_touch(view, 1, ui, false, false)
	_touch(view, 0, world, false, true)
	b.cancel_selection()
	view.reset_gestures()
	_touch(view, 1, ui, true, false)
	_touch(view, 0, world, true, true)
	_touch(view, 1, ui, false, false)
	_touch(view, 0, world, false, true)
	_check.call(taps.is_empty(), "UI-first mixed gesture also suppresses a later world tap")
	taps.clear()
	view.reset_gestures()
	_touch(view, 0, world, true, true)
	_touch(view, 1, world + Vector2(100, 0), true, true)
	view.set_zoom(80.0)
	drag.index = 1
	drag.position = world + Vector2(200, 0)
	view._unhandled_input(drag)
	_check.call(is_equal_approx(view.zoom, 40.0), "two accepted world fingers still pinch to zoom normally")
	_touch(view, 1, drag.position, false, true)
	_touch(view, 0, world, false, true)
	_check.call(taps.is_empty(), "ordinary pinch releases never become taps")
	view.reset_gestures()
	_touch(view, 0, world, true, true)
	_touch(view, 0, world, false, true)
	_check.call(taps.size() == 1, "an isolated short world touch still selects normally")
	view.reset_gestures()
	view.world_tapped.disconnect(receive)
	await runner.get_tree().process_frame
	_check.call(view.gesture.points.is_empty(), "deferred releases leave no accepted touch pointers")


func _ios_foreground(game: Node3D) -> void:
	var b: Node3D = game.builder
	var before := SaveStore.encode(b.snapshot(), b.structures)
	b.begin_road()
	b.preview_road(Vector2i.ZERO, Vector2i(3, 0))
	game.view.gesture.press(0, Vector2(640, 350))
	b._dirty = true
	game._ios_resume = "previous-foreground"
	game._check_ios_resume()
	_check.call(b.mode == b.Mode.VIEW and not b.has_selection and game.view.gesture.points.is_empty(), "iOS foreground without a focus callback cancels the pending road and touch")
	_check.call(game.view.input_enabled and b.simulation_enabled and not b._dirty and SaveStore.encode(b.snapshot(), b.structures) == before, "foreground fallback saves committed state and restores controls")
	b.begin_road()
	game._check_ios_resume()
	_check.call(b.mode == b.Mode.ROAD, "the same foreground marker cannot cancel the next edit")
	b.cancel_selection()


func _load_resume(game: Node3D) -> void:
	var probe := preload("res://tests/device/load_probe.gd").new()
	probe.game = game
	probe.b = game.builder
	probe.log_file = FileAccess.open(game.builder.save_path + ".frames", FileAccess.WRITE_READ)
	probe.resume_marker = "previous-foreground"
	probe.last = 1
	probe.elapsed = 60000000
	probe.last_save = probe.elapsed
	probe.frames.append(20000)
	probe._draw()
	_check.call(probe.elapsed == 0 and probe.last_save == 0 and probe.frames.is_empty(), "UIKit return resets load timing before counting the suspended interval")
	probe.log_file.seek(0)
	_check.call(JSON.parse_string(probe.log_file.get_line()).event == "frames" and JSON.parse_string(probe.log_file.get_line()).event == "return", "load report closes the interrupted batch before marking a new run")
	probe.free()


func _full_plot(game: Node3D) -> void:
	var b: Node3D = game.builder
	var map: DataMap = b._fresh_city("sandbox")
	map.structures.clear()
	map.population = 200
	map.peak_population = 200
	for x: int in range(-16, 16):
		for y: int in range(-16, 16):
			var cell := DataStructure.new()
			cell.position = Vector2i(x, y)
			cell.structure = 0 if y % 4 == 0 or x == 0 else (13 if x % 5 == 0 else 7)
			if cell.position == Vector2i(1, 1):
				cell.structure = 15
			elif cell.position == Vector2i(1, 2):
				cell.structure = 16
			elif cell.position == Vector2i(1, -1):
				cell.structure = 6
			map.structures.append(cell)
	b._apply_map(map)
	game._start()
	var before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	_check.call(b.gridmap.get_used_cells().size() == 1024, "full-plot fixture uses all 1024 owned cells without overlap")
	_check.call(b.life.walkers.size() <= CityLife.MAX_RESIDENTS and b.life.traffic.cars.size() <= CityTraffic.MAX_CARS and b.life._markers.get_child_count() <= CityLife.MAX_MARKERS, "full plot respects resident, vehicle and warning-node limits")
	for layer: String in CityServiceView.LAYERS:
		game._action("service_" + layer)
		var overlay: CityServiceOverlay = game.service_overlay
		var drawn: int = 0
		for batch: MultiMeshInstance3D in overlay._batches:
			drawn += batch.multimesh.instance_count
		_check.call(drawn == overlay.entries.size() and drawn <= 1024 and overlay._coverage_batch.multimesh.instance_count <= 1024, "full-plot %s overlay draws every relevant cell within its cap" % layer)
		var count: int = overlay.rebuild_count
		game._refresh()
		_check.call(count == overlay.rebuild_count, "full-plot %s refresh does not rebuild unchanged batches" % layer)
	game._action("service_close")
	_check.call(SaveStore.encode(b.snapshot(), b.structures) == before and b.map.completed_objectives.is_empty(), "full-plot inspection changes no money, campaign progress or map cells")
	_check.call(b.save_city(true) == OK and b.load_city() and b.gridmap.get_used_cells().size() == 1024, "maximum-size city saves and reloads through the production save service")
	_check.call(CityNeighborhood.report(b.snapshot(), b.economy, b.structures).complete, "full-plot neighborhood report remains derived from the actual connected homes")
	var evidence: Dictionary = {"occupied_cells": b.gridmap.get_used_cells().size(), "connected_roads": b.economy.connected_roads.size(), "connected_homes": b.economy.connected_houses, "population": b.map.population, "cars": b.life.traffic.cars.size(), "walkers": b.life.walkers.size(), "warning_nodes": b.life._markers.get_child_count(), "service_batches": game.service_overlay.get_child_count(), "real_device_fps_measured": false}
	DirAccess.make_dir_recursive_absolute("res://build/evidence/interaction-qa")
	var report := FileAccess.open("res://build/evidence/interaction-qa/full-plot.json", FileAccess.WRITE)
	report.store_string(JSON.stringify(evidence, "\t"))
	report.close()


func _touch(view: Node3D, index: int, point: Vector2, pressed: bool, world: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	view._input(event)
	if world:
		view._unhandled_input(event)
