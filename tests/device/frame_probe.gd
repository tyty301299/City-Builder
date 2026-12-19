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
	report = FileAccess.open("user://qa-frames.jsonl", FileAccess.WRITE)
	if report:
		RenderingServer.frame_post_draw.connect(_drawn)
	if OS.get_environment("CITY_QA_SESSION") in ["save", "resume"]:
		call_deferred("_check_campaign")


func _state(data: DataMap, builder: Node) -> Dictionary:
	var result := SaveStore.encode(data, builder.structures)
	result.cells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.x < b.x if a.x != b.x else a.z < b.z)
	return result


func _check_campaign() -> void:
	var mode := OS.get_environment("CITY_QA_SESSION")
	var game := get_tree().current_scene
	var b: Node = game.builder
	var folder := ProjectSettings.globalize_path("user://qa-session")
	var path := folder.path_join("city-v1.json")
	if mode == "save":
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
