extends Node
## Native rendered evidence for traffic, an optional project and sound controls.

var _directory: String


func _ready() -> void:
	_directory = ProjectSettings.globalize_path("res://build/evidence/life-stage-e")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_directory = argument.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(_directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = _directory.path_join("fixture/city-v1.json")
	add_child(game)
	Audio.enabled = true
	game.hud._sound_toggle.set_pressed_no_signal(true)
	var map: DataMap = b._fresh_city("campaign")
	map.population = 80
	map.peak_population = 80
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		map.completed_objectives.append(str(objective.id))
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		map.seen_stories.append(str(story.id))
	for x: int in range(-3, 4):
		_put(map, Vector2i(x, 0), 0)
	for x: int in range(-2, 3):
		_put(map, Vector2i(x, -1), 7)
	_put(map, Vector2i(-3, 1), 15)
	_put(map, Vector2i(3, 1), 16)
	b._apply_map(map)
	game._start()
	b.set_process(false)
	b.life.set_process(false)
	b.life.traffic.set_process(false)
	game.view.frame_cells(b.gridmap.get_used_cells(), true)
	game.view.focus_cell(Vector2i(1, 0), true)
	game.hud._toast.hide()
	await _capture("traffic-overview")
	game._action("neighborhood")
	await _capture("project-ready")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	game._action("project_place")
	assert(b.mode == b.Mode.BUILD, "fixture failed to open project preview")
	await _capture("project-placement")
	assert(b.mode == b.Mode.BUILD, "fixture preview was interrupted before capture completed")
	game._action("confirm")
	assert(CityNeighborhood.report(b.snapshot(), b.economy, b.structures).complete, "fixture did not commit a qualifying fountain")
	assert(b.life._gathering.get_child_count() == CityLife.MAX_GATHERING)
	b.feedback.clear_effects()
	game.hud._toast.hide()
	game._action("neighborhood")
	await _capture("project-complete")
	game._action("project_close")
	b.cancel_selection()
	game.hud.set_scenic(true)
	game.view.frame_cells(b.gridmap.get_used_cells(), true)
	await _capture("gathering-scenic")
	game.hud.set_scenic(false)
	b.life.active = true
	b.life.traffic._process(0.25)
	await _capture("traffic-moved")
	b.life.reduced_motion = true
	await _capture("reduced-motion")
	b.gridmap.set_cell_item(Vector3i(3, 0, 1), GridMap.INVALID_CELL_ITEM)
	b._rebuild_economy()
	b.changed.emit()
	await _capture("services-lost")
	game._open_menu()
	assert(game.get_node("AudioStreamPlayer").stream_paused)
	await _capture("sound-menu")
	game.hud._sound_toggle.set_pressed_no_signal(false)
	game._action("toggle_sound")
	assert(not Audio.enabled and Audio.queue.is_empty())
	await _capture("sound-muted")
	# Native-only audio smoke: check queue cap and clear/resume without recording sound.
	Audio.enabled = true
	Audio.set_suspended(false)
	for i: int in range(100):
		Audio.cue("project")
	assert(Audio.queue.size() == Audio.MAX_QUEUE)
	await get_tree().process_frame
	Audio.set_suspended(true)
	assert(Audio.queue.is_empty() and Audio.available.size() == Audio.num_players)
	Audio.set_suspended(false)
	Audio.cue("arrivals")
	await get_tree().process_frame
	Audio.clear()
	print("LIFE NATIVE CHECKS: audio queue bounded, players cleared, cues resumed")
	b._dirty = false
	b._save_debounce.stop()
	if OS.get_cmdline_user_args().has("--capture-only"):
		get_tree().quit()


func _capture(label: String) -> void:
	for i: int in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_directory.path_join(label + ".png"))


func _put(map: DataMap, point: Vector2i, item: int) -> void:
	for existing: DataStructure in map.structures:
		if existing.position == point:
			existing.structure = item
			return
	var cell := DataStructure.new()
	cell.position = point
	cell.structure = item
	map.structures.append(cell)
