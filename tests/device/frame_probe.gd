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
