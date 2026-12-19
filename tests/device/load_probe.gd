extends Node
## Device-only workload. All edits and autosaves go to an isolated Sandbox slot.
const LIMIT := 1200000000
var mode := OS.get_environment("CITY_QA_SESSION")
var game: Node
var b: Node
var log_file: FileAccess
var last := 0
var elapsed := 0
var frames := PackedInt64Array()
var paused := false
var finished := false
var checkpoint := {}
var zoom_out := 0.0
var last_save := 0
var active := false
var resume_marker := ""
var initial_cells := []
var before_draw := 0


func _ready() -> void:
	set_process(false)
	call_deferred("_start")


func _start() -> void:
	game = get_tree().current_scene
	b = game.builder
	var folder := ProjectSettings.globalize_path("user://qa-load-city")
	DirAccess.make_dir_recursive_absolute(folder)
	game._slots = CitySlots.new(folder.path_join("city-v1.json"))
	b.save_path = game._slots.path_for("campaign")
	var path: String = game._slots.path_for("sandbox")
	log_file = FileAccess.open("user://qa-" + mode + ".jsonl", FileAccess.WRITE)
	if mode == "load":
		var city: DataMap = b._fresh_city("sandbox")
		city.structures.clear()
		city.population = 200
		city.peak_population = 200
		for x in range(-16, 16):
			for y in range(-16, 16):
				var cell := DataStructure.new()
				cell.position = Vector2i(x, y)
				cell.structure = 0 if y % 4 == 0 or x == 0 else (13 if x % 5 == 0 else 7)
				if cell.position == Vector2i(1, 1):
					cell.structure = 15
				elif cell.position == Vector2i(1, 2):
					cell.structure = 16
				elif cell.position == Vector2i(1, -1):
					cell.structure = 6
				city.structures.append(cell)
		if SaveStore.write(path, city, b.structures) != OK:
			return
	var stored := SaveStore.read_file(path, b.structures, "sandbox")
	if stored == null:
		return
	game._action("open_sandbox")
	if game._menu_open or b.save_path != path:
		return
	b.life.reduced_motion = false
	zoom_out = game.view.zoom
	active = true
	resume_marker = OS.get_environment("CITY_IOS_RESUME")
	_record("open", {"matches": _state() == get_parent()._state(stored, b),
		"homes": b.economy.connected_houses, "roads": b.economy.connected_roads.size(),
		"cells": b.gridmap.get_used_cells().size(), "pid": OS.get_process_id()})
	if mode == "load":
		DisplayServer.screen_set_keep_on(true)
		b.checkpoint_finished.connect(_checkpoint)
		RenderingServer.frame_pre_draw.connect(_pre_draw)
		RenderingServer.frame_post_draw.connect(_draw)
		set_process(true)
	elif mode == "interrupt":
		DisplayServer.screen_set_keep_on(false)
		initial_cells = _state().cells
		set_process(true)
		get_window().focus_exited.connect(_log_focus.bind("window_out"))
		get_window().focus_entered.connect(_log_focus.bind("window_in"))
		get_tree().create_timer(2.0).timeout.connect(_heartbeat)
		_preview()


func _log_focus(event: String) -> void:
	_record(event, {"pending": b.has_selection, "background": game._backgrounded})


func _heartbeat() -> void:
	_log_focus("tick")
	get_tree().create_timer(2.0).timeout.connect(_heartbeat)


func _preview() -> void:
	b.begin_road()
	b.preview_road(Vector2i.ZERO, Vector2i(2, 0))
	_record("preview", {"pending": b.has_selection})


func _state() -> Dictionary:
	return get_parent()._state(b.snapshot(), b)


func _record(event: String, extra: Dictionary = {}) -> void:
	var row := {"event": event, "unix": Time.get_unix_time_from_system(), "us": elapsed,
		"population": b.map.population, "cars": b.life.traffic.cars.size(), "walkers": b.life.walkers.size(),
		"sim": b.simulation_enabled, "motion": b.life.active and not b.life.reduced_motion,
		"cycle": b.map.cycle_seconds, "zoom": game.view.zoom}
	row.merge(extra)
	log_file.store_line(JSON.stringify(row))
	log_file.flush()


func _process(_delta: float) -> void:
	if mode == "interrupt":
		var marker := OS.get_environment("CITY_IOS_RESUME")
		if marker != resume_marker:
			resume_marker = marker
			call_deferred("_check_foreground")
		return
	if paused or finished:
		return
	var t := elapsed / 1000000.0
	game.view.camera_position = Vector3(5 * sin(t * 0.31), 0.75, 5 * sin(t * 0.23))
	game.view.set_zoom(lerpf(26.0, zoom_out, 0.5 + 0.5 * cos(t * PI / 15.0)))
	if elapsed - last_save >= 60000000:
		last_save = elapsed
		b._periodic_save(true)


func _checkpoint(error: int, dispatch_us: int, total_us: int) -> void:
	_record("save", {"ok": error == OK, "dispatch_us": dispatch_us, "total_us": total_us})


func _pre_draw() -> void:
	before_draw = Time.get_ticks_usec()


func _check_foreground() -> void:
	var stored := SaveStore.read_file(b.save_path, b.structures, "sandbox")
	_record("foreground", {"canceled": not b.has_selection and b.mode == b.Mode.VIEW,
		"input": game.view.input_enabled and b.input_enabled,
		"intact": initial_cells == _state().cells,
		"saved": stored != null and get_parent()._state(stored, b).cells == initial_cells})
	_preview()


func _restart_load() -> void:
	resume_marker = OS.get_environment("CITY_IOS_RESUME")
	frames.clear()
	last = 0
	elapsed = 0
	last_save = 0


func _draw() -> void:
	if paused or finished:
		return
	# UIKit can suspend rendering without sending a Godot pause notification.
	if OS.get_environment("CITY_IOS_RESUME") != resume_marker:
		_flush()
		_restart_load()
		_record("return", {"source": "UIKit"})
	var now := Time.get_ticks_usec()
	if last > 0:
		if now - last > 50000:
			_record("stall", {"gap_us": now - last, "before_draw_us": before_draw - last,
				"draw_us": now - before_draw, "saving": b._writer != null})
		frames.append(now - last)
		elapsed += now - last
	last = now
	if frames.size() >= 120 or elapsed >= LIMIT:
		_flush()
	if elapsed >= LIMIT:
		finished = true
		set_process(false)
		RenderingServer.frame_post_draw.disconnect(_draw)
		RenderingServer.frame_pre_draw.disconnect(_pre_draw)
		var saved: bool = b.save_city(true) == OK
		var stored := SaveStore.read_file(b.save_path, b.structures, "sandbox")
		_record("done", {"saved": saved, "matches": stored != null and _state() == get_parent()._state(stored, b)})


func _flush() -> void:
	if not frames.is_empty():
		_record("frames", {"frame_us": frames})
		frames.clear()


func _notification(what: int) -> void:
	if not active:
		return
	if mode == "interrupt" and what >= 1000:
		_log_focus("notification-" + str(what))
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if not paused:
			checkpoint = _state()
			_flush()
			paused = true
			last = 0
		_record("pause" if what == NOTIFICATION_APPLICATION_PAUSED else "focus_out")
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN] and paused:
		paused = false
		if mode == "load" and not finished:
			_restart_load()
		var stored := SaveStore.read_file(b.save_path, b.structures, "sandbox")
		_record("return", {"unchanged": checkpoint == _state(),
			"saved": stored != null and checkpoint == get_parent()._state(stored, b),
			"canceled": b.mode == b.Mode.VIEW and not b.has_selection})
		call_deferred("_verify_active")


func _verify_active() -> void:
	await get_tree().process_frame
	_record("resumed", {"input": game.view.input_enabled and b.input_enabled})
	if mode == "interrupt":
		_preview()
