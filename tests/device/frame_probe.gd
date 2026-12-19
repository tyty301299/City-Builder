extends Node
## Local QA only. Frame submission intervals, not display presentation timestamps.
var report: FileAccess
var previous := 0
var phase := ""
var samples := PackedInt64Array()
var touches := 0
var elapsed := 0
var paused := false


func _ready() -> void:
	if not OS.has_feature("ios") or OS.has_environment("SIMULATOR_UDID"):
		queue_free()
		return
	if OS.get_environment("CITY_QA_SESSION") in ["force", "recover"]:
		call_deferred("_force_check")
		return
	if OS.get_environment("CITY_QA_SESSION") in ["load", "interrupt", "reload"]:
		add_child(load("res://load_probe.gd").new())
		return
	report = FileAccess.open("user://qa-frames.jsonl", FileAccess.WRITE)
	if report:
		RenderingServer.frame_post_draw.connect(_drawn)
	if OS.get_environment("CITY_QA_SESSION") in ["save", "resume", "touch", "touch-reopen"]:
		call_deferred("_check_campaign")


func _state(data: DataMap, builder: Node) -> Dictionary:
	var result := SaveStore.encode(data, builder.structures)
	result.cells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.x < b.x if a.x != b.x else a.z < b.z)
	return result


func _force_check() -> void:
	var game := get_tree().current_scene
	var b: Node = game.builder
	var mode := OS.get_environment("CITY_QA_SESSION")
	var root := ProjectSettings.globalize_path("user://qa-force")
	DirAccess.make_dir_recursive_absolute(root)
	game._slots = CitySlots.new(root.path_join("city-v1.json"))
	b.save_path = game._slots.path_for("campaign")
	b.set_process(false)
	var path: String = game._slots.path_for("sandbox")
	var checks := {}
	var expected := root.path_join("expected.json")
	if mode == "force":
		game._action("create_sandbox")
		if game._menu_open or b.save_path != path:
			return
		var states := []
		for x in [2, 3]:
			b.begin_road()
			b.preview_road(Vector2i(x, 0), Vector2i(x, 0))
			b.confirm_selection()
			await get_tree().process_frame
			await get_tree().process_frame
			states.append(JSON.stringify(_state(b.snapshot(), b)))
		var file := FileAccess.open(expected, FileAccess.WRITE)
		file.store_string(JSON.stringify(states))
		file.close()
		b.begin_road()
		b.preview_road(Vector2i(4, 0), Vector2i(5, 0))
		checks.pending = b.has_selection and not b._dirty
		checks.committed = b.gridmap.get_used_cells().size() == 5
	else:
		var states: Array = JSON.parse_string(FileAccess.get_file_as_string(expected))
		game._action("open_sandbox")
		if game._menu_open or b.save_path != path:
			return
		checks.primary = JSON.stringify(_state(b.snapshot(), b)) == states[1] and b.gridmap.get_used_cells().size() == 5
		checks.no_preview = not b.has_selection and b.mode == b.Mode.VIEW
		# Only corrupt a disposable copy, never the source or a player's slot.
		var damaged := root.path_join("damaged.json")
		if DirAccess.copy_absolute(path + ".bak", damaged + ".bak") != OK:
			return
		var broken := FileAccess.open(damaged, FileAccess.WRITE)
		broken.store_string("{")
		broken.close()
		b.save_path = damaged
		checks.backup = b.load_city() and JSON.stringify(_state(b.snapshot(), b)) == states[0] and b.gridmap.get_used_cells().size() == 4
		checks.repaired = checks.backup and b.save_city(true) == OK and b.load_city() and JSON.stringify(_state(b.snapshot(), b)) == states[0]
		b.save_path = path
		checks.original = b.load_city() and JSON.stringify(_state(b.snapshot(), b)) == states[1]
	var out := FileAccess.open("user://qa-" + mode + ".json", FileAccess.WRITE)
	out.store_string(JSON.stringify({"pid": OS.get_process_id(), "checks": checks}))
	out.close()


func _check_campaign() -> void:
	var mode := OS.get_environment("CITY_QA_SESSION")
	var game := get_tree().current_scene
	var b: Node = game.builder
	var folder := ProjectSettings.globalize_path("user://qa-session")
	var path := folder.path_join("city-v1.json")
	if mode in ["touch", "touch-reopen"]:
		folder = ProjectSettings.globalize_path("user://qa-touch")
		path = folder.path_join("city-v1.json")
	if mode in ["save", "touch"]:
		DirAccess.make_dir_recursive_absolute(folder)
		if DirAccess.copy_absolute(ProjectSettings.globalize_path("user://city-v1.json"), path) != OK:
			return
	var data := SaveStore.read_file(path, b.structures, "campaign")
	if data == null:
		return
	game._slots = CitySlots.new(path)
	b.save_path = path
	game._action("open_campaign")
	if game._menu_open or b.save_path != path:
		return
	var matches := _state(data, b) == _state(b.snapshot(), b)
	if mode == "touch" and matches:
		await _exercise_touch(game)
		return
	var saved: bool = matches and b.save_city(true) == OK
	var result := FileAccess.open("user://qa-" + mode + ".json", FileAccess.WRITE)
	result.store_string(JSON.stringify({"matches": matches, "saved": saved, "cash": b.map.cash,
			"cells": b.gridmap.get_used_cells().size(), "pid": OS.get_process_id()}))
	result.close()
	if mode != "resume" or not saved:
		return
	# Exercise the actual camera and gesture handlers without generating user taps.
	var view: Node = game.view
	var center := get_viewport().get_visible_rect().size * 0.5
	var offset := Vector2(120, 0)
	view._press_pointer(100, center - offset)
	view._press_pointer(101, center + offset)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 30000 and touches == 0 and not paused:
		var t := (Time.get_ticks_msec() - start) / 1000.0
		var midpoint := center + Vector2(75 * sin(t), 30 * sin(2 * t))
		var span := offset * (0.8 + 0.2 * cos(1.5 * t))
		view._drag_pointer(100, midpoint - span)
		view._drag_pointer(101, midpoint + span)
		await get_tree().process_frame
	view._discard_pointer(100)
	view._discard_pointer(101)
	_flush()
	var done := FileAccess.open("user://qa-motion.json", FileAccess.WRITE)
	done.store_string(JSON.stringify({"elapsed_ms": Time.get_ticks_msec() - start, "touches": touches}))
	done.close()


func _finger(id: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = get_viewport().get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)


func _slide(id: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = get_viewport().get_final_transform() * at
	Input.parse_input_event(event)


func _tap_button(button: Button) -> bool:
	if not button.is_visible_in_tree() or button.disabled:
		return false
	var at := button.get_global_rect().get_center()
	_finger(0, at, true)
	await get_tree().process_frame
	_finger(0, at, false)
	for i in 4:
		await get_tree().process_frame
	return true


func _exercise_touch(game: Node) -> void:
	var b: Node = game.builder
	var view: Node = game.view
	var hud: Node = game.hud
	b.set_process(false)
	var initial := _state(b.snapshot(), b)
	var checks := {}
	var output := FileAccess.open("user://qa-touch.json", FileAccess.WRITE)
	await get_tree().create_timer(1.0).timeout
	var center := get_viewport().get_visible_rect().size * 0.5
	var taps: Array[Vector2] = []
	view.world_tapped.connect(func(p: Vector2) -> void: taps.append(p))
	var origin: Vector3 = view.position
	_finger(0, center, true)
	for i in range(1, 31):
		await get_tree().process_frame
		_slide(0, center + Vector2(i * 3, 0))
	_finger(0, center + Vector2(90, 0), false)
	await get_tree().process_frame
	checks.pan = origin.distance_to(view.position) > 0.1 and taps.is_empty()
	var midpoint := center + Vector2(60, 20)
	var plane := Plane(Vector3.UP, 0)
	var camera: Camera3D = view.camera
	var anchor: Vector3 = plane.intersects_ray(camera.project_ray_origin(midpoint), camera.project_ray_normal(midpoint))
	var distance: float = view.zoom
	_finger(0, midpoint - Vector2(150, 0), true)
	_finger(1, midpoint + Vector2(150, 0), true)
	for i in range(1, 61):
		await get_tree().process_frame
		_slide(0, midpoint - Vector2(150 - i, 0))
		_slide(1, midpoint + Vector2(150 - i, 0))
	_finger(1, midpoint + Vector2(90, 0), false)
	_finger(0, midpoint - Vector2(90, 0), false)
	await get_tree().process_frame
	var drift := camera.unproject_position(anchor).distance_to(midpoint)
	checks.pinch = absf(view.zoom / distance - 150.0 / 90.0) < 0.01 and drift < 1.0
	checks.no_accidental_tap = taps.is_empty() and view.gesture.points.is_empty()
	for i in 2:
		_finger(0, center, true)
		_finger(0, center, false)
	await get_tree().process_frame
	checks.rapid_taps = taps.size() == 2
	b.cancel_selection()
	view.frame_cells(b.gridmap.get_used_cells(), true)
	await get_tree().process_frame
	var build: Button = hud._dock_panel.get_child(0).get_child(0)
	var cost := 0
	var rewards := 0
	for step in ["cancel", "confirm"]:
		await _tap_button(build)
		await _tap_button(hud._category_buttons[0])
		await _tap_button(hud._draw_road)
		checks[step + "_toolbar"] = b.mode == b.Mode.ROAD
		if b.mode != b.Mode.ROAD:
			break
		var start := camera.unproject_position(Vector3(0, 0, -1))
		var finish := camera.unproject_position(Vector3(0, 0, -3))
		_finger(0, start, true)
		for i in range(1, 21):
			await get_tree().process_frame
			_slide(0, start.lerp(finish, i / 20.0))
		_finger(0, finish, false)
		await get_tree().process_frame
		var plan: Dictionary = b.road_plan()
		cost = plan.cost
		checks[step + "_preview"] = plan.error == "" and plan.new_cells.size() == 3 and _state(b.snapshot(), b) == initial
		if step == "cancel":
			await _tap_button(hud._cancel)
			checks.cancel = b.mode == b.Mode.VIEW and _state(b.snapshot(), b) == initial
		elif checks.confirm_preview:
			await _tap_button(hud._confirm)
			for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
				if objective.id in b.map.completed_objectives and objective.id not in initial.completed_objectives:
					rewards += int(objective.reward)
			var correct_path := true
			for z in [-1, -2, -3]:
				var item: int = b.gridmap.get_cell_item(Vector3i(0, 0, z))
				if item < 0 or b.structures[item].kind != CityEconomy.ROAD:
					correct_path = false
			checks.confirm = correct_path and b.gridmap.get_used_cells().size() == initial.cells.size() + 3
			checks.balance = b.map.cash == initial.cash - cost + rewards
	var written: bool = b.save_city(true) == OK
	var restored := SaveStore.read_file(b.save_path, b.structures, "campaign")
	checks.save = written and restored != null and _state(restored, b) == _state(b.snapshot(), b)
	output.store_string(JSON.stringify({"checks": checks, "drift_px": drift, "cost": cost, "rewards": rewards,
		"cells": b.gridmap.get_used_cells().size(), "cash": b.map.cash, "touches": touches,
		"pid": OS.get_process_id(), "taps": taps.size()}))
	output.close()
	_flush()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		touches += 1


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		paused = true
		_flush()
		previous = 0
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
		paused = false
		previous = 0


func _drawn() -> void:
	var game := get_tree().current_scene
	if paused or game == null or not game.is_node_ready():
		return
	var now := Time.get_ticks_usec()
	var current := "menu" if game._menu_open else "city"
	if current != phase:
		_flush()
		phase = current
		previous = 0
	if previous > 0:
		samples.append(now - previous)
		elapsed += now - previous
	previous = now
	if samples.size() >= 120 or elapsed >= 1200000000:
		_flush()
	if elapsed >= 1200000000:
		RenderingServer.frame_post_draw.disconnect(_drawn)
		report.close()
		queue_free()


func _flush() -> void:
	if samples.is_empty() or not report or not report.is_open():
		return
	var game := get_tree().current_scene
	report.store_line(JSON.stringify({"unix": Time.get_unix_time_from_system(), "phase": phase,
			"frame_us": samples, "touches": touches,
			"cells": game.builder.gridmap.get_used_cells().size() if game and game.is_node_ready() else -1}))
	report.flush()
	samples.clear()
	touches = 0
