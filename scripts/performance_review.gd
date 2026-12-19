extends Node
## Development-only synchronous workload benchmark, never gameplay FPS.

const STEP: float = 1.0 / 30.0
const WARMUP: int = 60
const STATS = preload("res://tests/frame_statistics.gd")

var _directory: String
var _frames: int = 300
## `--decorations`: fill the free land of each scenario with painted trees (up to the cap).
var _decorations: bool = false
var _game: Node3D
var _builder: Node3D
var _results: Array[Dictionary] = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("FAIL: workload benchmark requires a native renderer")
		get_tree().quit(2)
		return
	_directory = ProjectSettings.globalize_path("res://build/evidence/performance/run-%d" % Time.get_ticks_usec())
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report-dir="):
			_directory = argument.trim_prefix("--report-dir=")
		elif argument.begins_with("--frames="):
			_frames = argument.trim_prefix("--frames=").to_int()
		elif argument == "--decorations":
			_decorations = true
	if _frames < 60 or _frames > 1800 or DirAccess.make_dir_recursive_absolute(_directory) != OK:
		push_error("FAIL: invalid benchmark frames or report directory")
		get_tree().quit(2)
		return
	RenderingServer.render_loop_enabled = false
	_game = preload("res://scenes/main.tscn").instantiate()
	_builder = _game.get_node("Builder")
	_builder.save_path = _directory.path_join("fixture/city-v1.json")
	add_child(_game)
	_game._action("create_sandbox")
	Audio.enabled = false
	_game.get_node("AudioStreamPlayer").stop()
	for node: Node in [_builder, _builder.life, _builder.life.traffic, _game.view]:
		node.set_process(false)
	for node: Node in _builder.get_children():
		if node is Timer:
			node.stop()
	await _scenario("small_city", false, "")
	await _scenario("full_city", true, "")
	await _scenario("full_city_services", true, "power")
	var report: Dictionary = {"schema": 1, "game_version": ProjectSettings.get_setting("application/config/version"),
		"engine": Engine.get_version_info().string, "os": OS.get_name(), "cpu": OS.get_processor_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "gpu": RenderingServer.get_video_adapter_name(),
		"viewport": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
		"measurement": "synchronous update + forced draw + renderer sync; excludes event-loop wait and warmup",
		"displayed_fps_measured": false, "real_device_verified": false, "thermal_measured": false,
		"process_rss_measured": false, "dedicated_machine": false, "audio_enabled": false,
		"warmup_frames": WARMUP, "simulation_step_seconds": STEP, "scenarios": _results}
	var output := FileAccess.open(_directory.path_join("report.json"), FileAccess.WRITE)
	if output == null:
		push_error("FAIL: cannot write benchmark report")
		get_tree().quit(2)
		return
	output.store_string(JSON.stringify(report, "\t") + "\n")
	output.close()
	_builder._dirty = false
	_builder._save_debounce.stop()
	print("CITY BENCHMARK: COMPLETE · %d scenarios · %s" % [_results.size(), _directory])
	get_tree().quit()


func _scenario(label: String, full: bool, layer: String) -> void:
	_builder._apply_map(_map(full))
	_game.view.frame_cells(_builder.gridmap.get_used_cells(), true)
	var base_position: Vector3 = _game.view.camera_position
	var base_zoom: float = _game.view.zoom
	var samples: Array[float] = []
	var max_memory: int = 0
	var max_draw_calls: int = 0
	var max_objects: int = 0
	var interrupted: int = 0
	print("CITY BENCHMARK: " + label + " · warming up")
	for frame: int in range(WARMUP + _frames):
		await get_tree().process_frame
		if _game._backgrounded:
			interrupted += 1
			_game._backgrounded = false
		_game._sync_activity()
		_builder.input_enabled = false
		_game.view.input_enabled = false
		if _game.hud._service_layer != layer:
			_game._action("service_" + ("close" if layer.is_empty() else layer))
		var phase: float = frame * STEP
		_game.view.camera_position = base_position + Vector3(sin(phase) * 2.0, 0.0, cos(phase) * 2.0)
		_game.view.set_zoom(base_zoom * (0.9 + 0.1 * cos(phase * 0.7)))
		RenderingServer.force_sync()
		var start: int = Time.get_ticks_usec()
		_builder._process(STEP)
		_builder.life._process(STEP)
		_builder.life.traffic._process(STEP)
		_game.view._process(STEP)
		RenderingServer.force_draw(false, STEP)
		RenderingServer.force_sync()
		var elapsed: float = (Time.get_ticks_usec() - start) / 1000.0
		if frame >= WARMUP:
			samples.append(elapsed)
			max_memory = maxi(max_memory, int(Performance.get_monitor(Performance.MEMORY_STATIC)))
			max_draw_calls = maxi(max_draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			max_objects = maxi(max_objects, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
	_builder._dirty = false
	_builder._save_debounce.stop()
	var result: Dictionary = STATS.summarize(samples)
	result.merge({"name": label, "occupied_cells": _builder.gridmap.get_used_cells().size(),
		"population": _builder.map.population, "cars": _builder.life.traffic.cars.size(),
		"walkers": _builder.life.walkers.size(), "service_layer": layer,
		"allocator_bytes_peak_sampled": max_memory, "draw_calls_peak_sampled": max_draw_calls,
		"render_objects_peak_sampled": max_objects, "focus_restorations": interrupted,
		"decorations": _game.decor.count(),
		"raw_samples_ms": samples})
	_results.append(result)
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))
	print("CITY BENCHMARK: %s · p50 %.2f ms · p95 %.2f ms · max %.2f ms" % [label, result.p50_ms, result.p95_ms, result.max_ms])


func _map(full: bool) -> DataMap:
	var state: DataMap = _builder._fresh_city("sandbox")
	state.structures.clear()
	state.population = 200 if full else 40
	state.peak_population = state.population
	var extent: int = 16 if full else 4
	for x: int in range(-extent, extent):
		for y: int in range(-extent, extent):
			var cell := DataStructure.new()
			cell.position = Vector2i(x, y)
			cell.structure = 0 if y % 4 == 0 or x == 0 else (13 if x % 5 == 0 else 7)
			if cell.position == Vector2i(1, 1):
				cell.structure = 15
			elif cell.position == Vector2i(1, 2):
				cell.structure = 16
			elif cell.position == Vector2i(1, -1):
				cell.structure = 6
			state.structures.append(cell)
	if _decorations:
		var built: Dictionary = {}
		for cell: DataStructure in state.structures:
			built[cell.position] = true
		var bytes := PackedByteArray()
		for x: int in range(-16, 16):
			for z: int in range(-16, 16):
				for k: int in range(4):
					var point := Vector2(x - 0.25 + 0.5 * (k % 2), z - 0.25 + 0.5 * (k / 2))
					if built.has(Vector2i(x, z)) or bytes.size() >= CityDecorations.CAP * CityDecorations.RECORD:
						continue
					var record := PackedByteArray()
					record.resize(CityDecorations.RECORD)
					record.encode_u16(0, CityDecorations.quantize(point.x - CityTerrain.ORIGIN.x))
					record.encode_u16(2, CityDecorations.quantize(point.y - CityTerrain.ORIGIN.y))
					record[4] = posmod(x * 7 + z * 3 + k, CityDecorations.KIND_COUNT)
					record[5] = posmod(x * 31 + z * 17, 256)
					bytes.append_array(record)
		state.decorations = bytes
	return state
