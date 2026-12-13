class_name SandboxChecks
extends RefCounted

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	var directory: String = ProjectSettings.globalize_path("res://build/test-data/slots-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var game := preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = directory.path_join("city-v1.json")
	runner.add_child(game)
	await tree.process_frame
	var hud: CanvasLayer = game.hud
	var slots: CitySlots = game._slots
	_check.call(not bool(slots.availability().sandbox) and not bool(slots.availability().showcase), "new creative slots start empty without creating saves")
	_check.call(slots.path_for("campaign") == b.save_path and slots.path_for("sandbox") != b.save_path and slots.path_for("sandbox") != slots.path_for("showcase"), "all slots have distinct paths and campaign keeps its legacy filename")
	var legacy := b._fresh_city("campaign") as DataMap
	legacy.cash = 4321
	legacy.seen_stories.append("welcome")
	legacy.completed_objectives.append("c1_road")
	var old: Dictionary = SaveStore.encode(legacy, b.structures)
	old.schema_version = 2
	old.erase("play_mode")
	var campaign_path: String = slots.path_for("campaign")
	_write(campaign_path, JSON.stringify(old))
	var legacy_text: String = FileAccess.get_file_as_string(campaign_path)
	game._open_menu()
	_check.call(not hud._continue.disabled, "existing legacy campaign is offered in the start menu")
	hud._play_mode_buttons["sandbox"].pressed.emit()
	_check.call(hud.selected_play_mode == "sandbox" and hud._continue.disabled and not game._started and not b._dirty, "browsing Sandbox neither starts a city nor touches campaign data")
	_check.call(FileAccess.get_file_as_string(campaign_path) == legacy_text and not FileAccess.file_exists(slots.path_for("sandbox")), "browsing an empty slot never creates or rewrites saves")
	hud._play_mode_buttons["campaign"].pressed.emit()
	hud._continue.pressed.emit()
	b.simulation_enabled = false
	_check.call(b.map.play_mode == "campaign" and b.active_slot == "campaign" and b.map.cash == 4321 and b.map.seen_stories.has("welcome"), "v2 campaign opens with money, objectives and seen stories intact")
	_check.call(FileAccess.get_file_as_string(campaign_path) == legacy_text, "opening legacy data does not rewrite it just to migrate metadata")
	_place(b, 12, Vector2i(-2, -2))
	var campaign_before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	_check.call(b._dirty, "campaign edits are pending before changing slots")
	game._open_menu()
	hud._play_mode_buttons["sandbox"].pressed.emit()
	hud._new.pressed.emit()
	b.simulation_enabled = false
	_check.call(b.active_slot == "sandbox" and b.map.is_creative() and b.map.cash == 0 and b.gridmap.get_used_cells().size() == 3, "Sandbox starts in its own slot with three roads and no monetary sentinel")
	_check.call(SaveStore.encode(SaveStore.read_file(campaign_path, b.structures), b.structures) == campaign_before, "switching checkpoints unsaved campaign changes without granting creative progress")
	_check.call(not game._story_open and CityScenario.current(b.map).is_empty() and CityScenario.next_story(b.map).is_empty(), "Sandbox has no campaign objectives or story pause")
	_check.call(b.map.completed_objectives.is_empty() and b.map.seen_stories.is_empty() and CityScenario.advance(b.map, b.economy, true) == 0, "Sandbox never pretends to complete or reward the campaign")
	_check.call(hud._cash.text == "Miễn phí" and not hud._mission_progress.visible and hud._lock_labels.all(func(label: Label) -> bool: return label.text == "Miễn phí"), "creative HUD explicitly shows free building and unlocks every catalog card")
	hud._mission_button.pressed.emit()
	_check.call(hud._metrics_panel.visible and b.mode == b.Mode.VIEW, "creative guidance opens service details instead of forcing a quest placement")
	hud._hide_details()
	b.select_structure(10)
	b.selected_cell = Vector3i(0, 0, -1)
	b.has_selection = true
	b.selection_changed.emit()
	_check.call(b.structures[10].unlock_population > b.map.peak_population and b.selection_error().is_empty() and hud._confirm.text == "Xây miễn phí", "Sandbox builds a normally locked house at zero cash with clear confirmation")
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(Vector3i(0, 0, -1)) == 10 and b.map.cash == 0, "free construction places once without manufacturing money")
	var occupied_before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	b.confirm_selection()
	_check.call(SaveStore.encode(b.snapshot(), b.structures) == occupied_before, "free mode still refuses overwriting occupied cells")
	b.selected_cell = Vector3i(16, 0, 0)
	b.confirm_selection()
	_check.call(SaveStore.encode(b.snapshot(), b.structures) == occupied_before, "free mode still respects plot bounds")
	b.begin_road()
	b.preview_road(Vector2i(1, 0), Vector2i(4, 2))
	_check.call(b.road_plan().cost == 0 and b.selection_error().is_empty() and hud._confirm.text == "Xây miễn phí", "bulk road pricing obeys the creative rule rather than requiring cash")
	b.confirm_selection()
	_check.call(b.gridmap.get_used_cells().size() == 9 and b.map.cash == 0, "free road transaction builds all new cells")
	b.set_mode(b.Mode.DEMOLISH)
	b.selected_cell = Vector3i(0, 0, -1)
	b.has_selection = true
	b.confirm_selection()
	_check.call(b.gridmap.get_cell_item(Vector3i(0, 0, -1)) == -1 and b.map.cash == 0, "creative demolition cannot turn free buildings into cash")
	_place(b, 10, Vector2i(0, -1))
	_place(b, 15, Vector2i(-1, 1))
	_place(b, 16, Vector2i(1, 1))
	b.simulation_enabled = true
	for i: int in range(30):
		b._process(1.0)
	b.simulation_enabled = false
	_check.call(b.economy.upkeep > 0 and b.map.population > 0 and b.map.cash == 0, "residents and utilities simulate in Sandbox while upkeep and tax do not move money")
	_check.call(not game._story_open and b.map.completed_objectives.is_empty() and b.map.seen_stories.is_empty(), "thirty seconds of creative simulation cannot award campaign progress")
	game._open_menu()
	hud._motion_toggle.button_pressed = true
	var preferences := ConfigFile.new()
	preferences.load(directory.path_join("preferences.cfg"))
	_check.call(preferences.get_value("play", "last_mode", "") == "sandbox" and preferences.get_value("accessibility", "reduced_motion", false), "accessibility changes preserve last selected play mode")
	hud._motion_toggle.button_pressed = false
	var sandbox_before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	game._action("open_campaign")
	b.simulation_enabled = false
	_check.call(b.active_slot == "campaign" and SaveStore.encode(b.snapshot(), b.structures) == campaign_before, "returning to campaign restores its exact city and progression")
	_check.call(SaveStore.encode(SaveStore.read_file(slots.path_for("sandbox"), b.structures, "sandbox"), b.structures) == sandbox_before, "leaving Sandbox checkpoints only its own file")
	var campaign_bytes: String = FileAccess.get_file_as_string(campaign_path)
	var sandbox_bytes: String = FileAccess.get_file_as_string(slots.path_for("sandbox"))
	game._open_menu()
	game._action("new_showcase")
	b.simulation_enabled = false
	_check.call(b.active_slot == "showcase" and b.map.is_creative() and not b.gridmap.get_used_cells().is_empty(), "sample city uses a third creative slot")
	_check.call(b.map.completed_objectives.is_empty() and b.map.seen_stories.is_empty(), "sample does not fabricate completed campaign milestones")
	_check.call(FileAccess.get_file_as_string(campaign_path) == campaign_bytes and FileAccess.get_file_as_string(slots.path_for("sandbox")) == sandbox_bytes, "opening the sample cannot overwrite campaign or Sandbox")
	var showcase_bytes: String = FileAccess.get_file_as_string(slots.path_for("showcase"))
	game._open_menu()
	hud.select_play_mode("sandbox")
	hud._new.pressed.emit()
	_check.call(hud._dialog.visible and hud._pending_action == "create_sandbox" and FileAccess.get_file_as_string(slots.path_for("sandbox")) == sandbox_bytes, "resetting an existing slot requires a mode-specific confirmation before touching it")
	hud._dialog.hide()
	_check.call(b.active_slot == "showcase" and FileAccess.get_file_as_string(slots.path_for("sandbox")) == sandbox_bytes, "canceling reset keeps both current city and target save")
	hud._new.pressed.emit()
	hud.select_play_mode("campaign")
	hud._dialog.confirmed.emit()
	hud._dialog.hide()
	b.simulation_enabled = false
	_check.call(b.active_slot == "sandbox" and b.gridmap.get_used_cells().size() == 3, "confirmation retains its captured target even if menu selection later changes")
	_check.call(FileAccess.get_file_as_string(campaign_path) == campaign_bytes and FileAccess.get_file_as_string(slots.path_for("showcase")) == showcase_bytes, "resetting Sandbox leaves the other two slots byte-identical")
	_check.call(SaveStore.encode(SaveStore.read_file(slots.path_for("sandbox") + ".bak", b.structures, "sandbox"), b.structures) == sandbox_before, "reset preserves the previous creative city as its own backup")
	# Invalid destinations and failed writes must never discard the active city.
	var active_before: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	var active_path: String = b.save_path
	var wrong_path: String = directory.path_join("wrong-mode.json")
	_write(wrong_path, campaign_bytes)
	_check.call(not b.switch_city("sandbox", wrong_path) and not b.switch_city("sandbox", wrong_path, true), "typed slot rejects loading or replacing a campaign file as Sandbox")
	_check.call(FileAccess.get_file_as_string(wrong_path) == campaign_bytes and SaveStore.encode(b.snapshot(), b.structures) == active_before and b.save_path == active_path, "wrong-mode rejection preserves target bytes and active city")
	_check.call(not b.switch_city("campaign", active_path, true), "switching modes cannot alias the currently open save path")
	var blocker: String = directory.path_join("blocked")
	_write(blocker, "not a directory")
	b.save_path = blocker.path_join("city.json")
	b._dirty = true
	_check.call(not b.switch_city("campaign", campaign_path) and b.active_slot == "sandbox" and SaveStore.encode(b.snapshot(), b.structures) == active_before, "failed source checkpoint cancels switching instead of abandoning edits")
	b.save_path = active_path
	_check.call(b.save_city(true) == OK, "pending source remains saveable after storage is restored")
	_check.call(not b.switch_city("showcase", blocker.path_join("sample.json"), true) and b.active_slot == "sandbox" and b.save_path == active_path, "failed destination creation leaves source mode and path intact")
	var mismatch := b.map.duplicate(true) as DataMap
	b.map.play_mode = "campaign"
	_check.call(b.save_city(true) == ERR_INVALID_DATA, "in-memory mode mismatch cannot write through a creative slot")
	b.map = mismatch
	# Backup recovery remains bound to the requested mode.
	_write(active_path + ".bak", sandbox_bytes)
	_write(active_path, "{broken")
	_check.call(b.load_city() and b.active_slot == "sandbox" and b.gridmap.get_used_cells().size() == 11 and b.map.cash == 0, "corrupt creative primary recovers its own previous city")
	_check.call(FileAccess.get_file_as_string(campaign_path) == campaign_bytes, "creative backup recovery never mutates campaign")
	_check.call(b.save_city(true) == OK, "recovered creative state can be saved again")
	for invalid_mode: Variant in ["invalid", 0, null]:
		var invalid: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
		invalid.play_mode = invalid_mode
		_check.call(SaveStore.decode(invalid, b.structures) == null, "invalid play mode rejected: %s" % str(invalid_mode))
	var missing_mode: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	missing_mode.erase("play_mode")
	_check.call(SaveStore.decode(missing_mode, b.structures) == null, "schema 3 requires an explicit mode")
	var fake_progress: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	fake_progress.completed_objectives = ["c1_road"]
	_check.call(SaveStore.decode(fake_progress, b.structures) == null, "creative save rejects fabricated campaign progress")
	game._open_menu()
	var previous_size: Vector2i = tree.root.size
	for size: Vector2i in [Vector2i(667, 375), Vector2i(844, 390), Vector2i(1280, 720)]:
		tree.root.size = size
		for mode: String in CitySlots.MODES:
			hud.select_play_mode(mode)
			await tree.process_frame
			await tree.process_frame
			var card: Rect2 = hud._menu_card.get_global_rect()
			_check.call(hud.get_viewport().get_visible_rect().encloses(card) and card.encloses(hud._new.get_global_rect()) and card.encloses(hud._continue.get_global_rect()) and card.encloses(hud._play_mode_buttons[mode].get_global_rect()), "slot chooser and actions fit %s at %s" % [mode, size])
	tree.root.size = previous_size
	hud.select_play_mode("sandbox")
	var expected_resume: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	b._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check.call(not b.simulation_enabled and SaveStore.encode(SaveStore.read_file(active_path, b.structures, "sandbox"), b.structures) == expected_resume, "background save writes the active creative slot and pauses simulation")
	b._dirty = false
	game.queue_free()
	await tree.process_frame
	game = preload("res://scenes/main.tscn").instantiate()
	b = game.get_node("Builder")
	b.save_path = campaign_path
	runner.add_child(game)
	await tree.process_frame
	_check.call(game.hud.selected_play_mode == "sandbox" and not game.hud._continue.disabled and b.gridmap.get_used_cells().is_empty(), "fresh launch remembers last mode without auto-overwriting any city")
	game.hud._continue.pressed.emit()
	b.simulation_enabled = false
	_check.call(b.active_slot == "sandbox" and SaveStore.encode(b.snapshot(), b.structures) == expected_resume and not game._story_open, "Sandbox continues exactly after a full scene restart")
	game._open_menu()
	game.hud.select_play_mode("campaign")
	_check.call(b.active_slot == "sandbox" and b.save_path == active_path and b.map.play_mode == "sandbox", "selecting a menu tab alone never changes the active save binding")
	b._dirty = false
	game.queue_free()
	await tree.process_frame


func _place(builder: Node3D, index: int, cell: Vector2i) -> void:
	builder.select_structure(index)
	builder.selected_cell = Vector3i(cell.x, 0, cell.y)
	builder.has_selection = true
	builder.confirm_selection()


func _write(path: String, value: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(value)
	file.close()
