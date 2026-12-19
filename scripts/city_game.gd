extends Node3D

@onready var builder: Node3D = $Builder
@onready var view: Node3D = $View
@onready var hud: CanvasLayer = $CanvasLayer
var _started: bool = false
var _menu_open: bool = true
var _flat_simulator_menu := false
var _backgrounded: bool = false
var _ios_resume := ""
var _story_open: bool = false
var _showcase: GridMap
var _slots: CitySlots
var _plot_material: ShaderMaterial
var _land_camera: Dictionary = {}
var _previous_edit_mode: int = 0
var service_overlay: CityServiceOverlay
var _project_map_id: int = 0
var _project_complete: bool = false
var _project_placement: bool = false
var sculpt: CitySculpt
var decor: CityDecorations
var _decor_map_id: int = 0
var _last_cycle: int = -1
## Saved on entering photo mode, restored on leaving: camera and sky.
var _photo_camera: Dictionary = {}
var _photo_sky: Dictionary = {}
## Player settings (preferences.cfg): see _load_settings.
var settings: Dictionary = {"auto_cycle": true, "effects": 1.0, "ambience": 1.0, "quality": 0}
var _default_msaa: int = Viewport.MSAA_2X
var _default_scale: float = 1.0
var _default_fps: int = 0
var _daylight_node: Node
const AMBIENCE_DB: float = -30.0
## Ambience is this much quieter at full night.
const NIGHT_HUSH_DB: float = -7.0
const QUALITY_NAMES: Array[String] = ["beautiful", "battery"]


func _ready() -> void:
	set_process(OS.has_feature("ios"))
	set_process_input(OS.has_feature("ios"))
	_ios_resume = OS.get_environment("CITY_IOS_RESUME")
	if OS.has_feature("ios") and OS.has_environment("SIMULATOR_UDID"):
		var profile := OS.get_environment("CITY_BUILDER_RENDER")
		if profile in ["light", "baseline"]:
			_setup_simulator_render(profile)
	_plot_material = (($Ground.mesh as PlaneMesh).material as ShaderMaterial).duplicate() as ShaderMaterial
	$Ground.material_override = _plot_material
	builder.terrain.attach_overlay($Ground, _plot_material)
	if DisplayServer.get_name() != "headless":
		get_window().title = str(ProjectSettings.get_setting("application/config/name")) + " · " + str(ProjectSettings.get_setting("application/config/version", "0.4.9"))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--save-dir="):
			builder.save_path = argument.trim_prefix("--save-dir=").path_join("city-v1.json")
	_slots = CitySlots.new(builder.save_path)
	hud.initialize(builder.structures)
	service_overlay = CityServiceOverlay.new()
	add_child(service_overlay)
	service_overlay.configure(builder.gridmap.mesh_library, builder.structures.size())
	var preferences := ConfigFile.new()
	if preferences.load(builder.save_path.get_base_dir().path_join("preferences.cfg")) == OK:
		var reduced: Variant = preferences.get_value("accessibility", "reduced_motion", false)
		builder.feedback.reduced_motion = reduced if reduced is bool else false
		var last_mode: Variant = preferences.get_value("play", "last_mode", "campaign")
		if last_mode is String and CitySlots.MODES.has(last_mode):
			hud.select_play_mode(last_mode)
		var sound_enabled: Variant = preferences.get_value("audio", "enabled", true)
		Audio.enabled = sound_enabled if sound_enabled is bool else true
		_load_settings(preferences)
	hud._motion_toggle.set_pressed_no_signal(builder.feedback.reduced_motion)
	hud._sound_toggle.set_pressed_no_signal(Audio.enabled)
	$AudioStreamPlayer.stream_paused = true
	builder.life.reduced_motion = builder.feedback.reduced_motion
	view.world_tapped.connect(_on_world_tapped)
	view.framing_requested.connect(_action.bind("camera_center"))
	view.road_started.connect(builder.road_stroke_started)
	view.road_updated.connect(builder.road_stroke_updated)
	view.road_canceled.connect(builder.clear_road_preview)
	_setup_decor()
	_setup_sculpt()
	_default_msaa = get_viewport().msaa_3d
	_default_scale = get_viewport().scaling_3d_scale
	_default_fps = Engine.max_fps
	_apply_settings()
	hud.photo_hour_requested.connect(_on_photo_hour)
	hud.volume_requested.connect(_on_volume)
	builder.selection_changed.connect(_clear_built_decor)
	hud.structure_selected.connect(builder.select_structure)
	hud.action_requested.connect(_action)
	hud.scenic_changed.connect(_on_scenic_changed)
	hud.service_layer_changed.connect(_on_service_layer_changed)
	hud.confirmation_changed.connect(_on_confirmation_changed)
	builder.changed.connect(_refresh)
	builder.selection_changed.connect(_refresh)
	builder.notice.connect(hud.show_notice)
	builder.slot_action_requested.connect(_action)
	builder.placement_committed.connect(_on_placement_committed)
	# Time of day and weather: purely visual (scripts/city_daylight.gd).
	var daylight := CityDaylight.new()
	daylight.name = "Daylight"
	add_child(daylight)
	_refresh()
	_open_menu()
	if not _flat_simulator_menu:
		_show_menu_city()


func _setup_simulator_render(profile: String) -> void:
	var viewport := get_viewport()
	_flat_simulator_menu = profile == "light" and RenderingServer.get_video_adapter_name().contains("Software")
	if _flat_simulator_menu:
		# Reduce software rasterization cost while keeping the HUD at native resolution.
		viewport.msaa_3d = Viewport.MSAA_DISABLED
		viewport.scaling_3d_scale = 0.5
		$Sun.shadow_enabled = false
		Engine.max_fps = 30
	var report := FileAccess.open("user://simulator-" + profile + ".jsonl", FileAccess.WRITE)
	if report == null:
		return
	report.store_line(JSON.stringify({
		"profile": profile, "pid": OS.get_process_id(), "adapter": RenderingServer.get_video_adapter_name(),
		"window": str(get_window().size), "scale": viewport.scaling_3d_scale,
		"msaa": viewport.msaa_3d, "shadows": $Sun.shadow_enabled, "cap": Engine.max_fps,
		"flat_menu": _flat_simulator_menu,
	}))
	report.flush()
	_measure_simulator_frames(report)


func _measure_simulator_frames(report: FileAccess) -> void:
	# Bound diagnostics to startup. Measure engine intervals, including stalls.
	for warmup in range(3):
		await get_tree().process_frame
	var previous := Time.get_ticks_usec()
	for batch in range(3):
		var intervals := PackedInt64Array()
		var menu := _menu_open
		for frame in range(10):
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			intervals.append(now - previous)
			previous = now
		report.store_line(JSON.stringify({"menu": menu and _menu_open, "frame_us": intervals}))
		report.flush()
		previous = Time.get_ticks_usec()
	report.close()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if hud.settings_visible() and event.keycode == KEY_ESCAPE:
		_action("settings_close")
		get_viewport().set_input_as_handled()
		return
	if hud.is_photo() and not _menu_open:
		if event.keycode == KEY_ESCAPE:
			_action("photo_exit")
			get_viewport().set_input_as_handled()
		return
	if decor.active and not _menu_open:
		if event.keycode == KEY_ESCAPE:
			_action("decor_done")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_Z and (event.ctrl_pressed or event.meta_pressed):
			_action("decor_undo")
			get_viewport().set_input_as_handled()
		return
	if sculpt.active and not _menu_open:
		if event.keycode == KEY_ESCAPE:
			_action("sculpt_done")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_Z and (event.ctrl_pressed or event.meta_pressed):
			_action("sculpt_undo")
			get_viewport().set_input_as_handled()
		return
	if not _menu_open:
		return
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		var availability: Dictionary = _slots.availability()
		var action: String = "open_" if bool(availability.get(hud.selected_play_mode, false)) else "new_"
		_action(action + hud.selected_play_mode)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and _started:
		_action("resume")
		get_viewport().set_input_as_handled()


func _show_menu_city() -> void:
	# Visual backdrop only: never enters the player's map, economy or save.
	var sample := load("res://sample map/map.res") as DataMap
	if sample == null:
		return
	# Cells only (no library): the structures view draws them on the land, like the city.
	_showcase = GridMap.new()
	_showcase.name = "MenuShowcase"
	_showcase.cell_size = builder.gridmap.cell_size
	_showcase.cell_center_x = false
	_showcase.cell_center_y = false
	_showcase.cell_center_z = false
	add_child(_showcase)
	for cell: DataStructure in sample.structures:
		if cell.structure >= 0 and cell.structure < builder.structures.size() and BuildRules.contains(cell.position):
			_showcase.set_cell_item(Vector3i(cell.position.x, 0, cell.position.y), cell.structure, cell.orientation)
	var roads: Array[int] = []
	for item: int in range(builder.structures.size()):
		if builder.structures[item].kind == CityEconomy.ROAD:
			roads.append(item)
	var drawing := CityStructuresView.new()
	drawing.manage_decks = false
	_showcase.add_child(drawing)
	drawing.configure(_showcase, builder.terrain, builder.gridmap.mesh_library, roads)
	drawing.sync()
	_showcase.add_child(CityLife.backdrop(sample, builder.structures, builder.gridmap.mesh_library, builder.feedback.reduced_motion))
	view.frame_cells(_showcase.get_used_cells(), true)


func _on_scenic_changed(enabled: bool) -> void:
	builder.life.set_markers_visible(not enabled and not hud.is_photo() and not decor.active)
	$CityEntrance.visible = not enabled and not hud.is_photo()
	if is_instance_valid(service_overlay):
		service_overlay.visible = not enabled and not hud._service_layer.is_empty()


func _on_service_layer_changed(layer: String) -> void:
	service_overlay.visible = not layer.is_empty()
	builder.life.set_markers_visible(layer.is_empty() and not hud._scenic and not hud.is_photo() and not decor.active)


func _on_placement_committed(_cell: Vector2i, item: int) -> void:
	if _project_placement and builder.structures[item].resource_path.get_file().get_basename() == CityNeighborhood.FOUNTAIN_ID:
		_project_placement = false
		builder.cancel_selection()


func _on_confirmation_changed(enabled: bool) -> void:
	if enabled:
		builder.cancel_selection()
		view.reset_gestures()
	_sync_activity()


func _refresh() -> void:
	if _previous_edit_mode == builder.Mode.EXPAND and builder.mode != builder.Mode.EXPAND:
		_restore_land_camera()
	_previous_edit_mode = builder.mode
	if builder.mode != builder.Mode.BUILD or builder.structures[builder.index].resource_path.get_file().get_basename() != CityNeighborhood.FOUNTAIN_ID:
		_project_placement = false
	view.road_drawing = builder.mode == builder.Mode.ROAD
	if sculpt.active and builder.mode != builder.Mode.VIEW:
		_set_sculpt(false)
	if decor.active and builder.mode != builder.Mode.VIEW:
		_set_decor(false)
	view.plain_view = builder.mode == builder.Mode.VIEW and not sculpt.active and not decor.active
	view.sculpting = sculpt.active or decor.active
	_sync_city_extras()
	$Ground.visible = builder.mode != builder.Mode.VIEW or sculpt.active
	var expansion: Dictionary = CityDevelopment.expansion_plan(builder.map)
	_plot_material.set_shader_parameter("owned_half", float(CityDevelopment.plot_size(builder.map.plot_tier)) / 2.0)
	_plot_material.set_shader_parameter("preview_half", float(expansion.new_size if builder.mode == builder.Mode.EXPAND else CityDevelopment.plot_size(builder.map.plot_tier)) / 2.0)
	var inspecting: bool = builder.mode == builder.Mode.VIEW and builder.has_selection and builder.gridmap.get_cell_item(builder.selected_cell) != -1
	hud.update_city(builder.map.cash, builder.index, builder.mode, builder.selection_error(), inspecting, builder.map.is_creative())
	hud.update_metrics(builder.map, builder.economy)
	var state: DataMap = builder.snapshot()
	if hud._growth_panel.visible:
		var options: Array[Dictionary] = CityGrowthChoices.options(state, builder.economy, builder.structures)
		if options.size() >= 2:
			hud._growth_panel.update_options(options)
		else:
			hud.set_growth_visible(false)
	var project: Dictionary = CityNeighborhood.report(state, builder.economy, builder.structures)
	hud.update_neighborhood(project)
	var map_id: int = builder.map.get_instance_id()
	if _project_map_id == map_id and bool(project.complete) and not _project_complete and _started and not _menu_open and not _backgrounded:
		Audio.cue("project")
		builder.feedback.placed(project.cell)
		hud.show_notice("Đã tạo góc sinh hoạt chung cho %d nhà" % project.homes)
	_project_map_id = map_id
	_project_complete = bool(project.complete)
	if not hud._service_layer.is_empty():
		service_overlay.update_view(hud._service_layer, state, builder.economy, builder.structures)
	hud._service_summary.text = CityServiceView.summary(hud._service_layer, builder.economy)
	if builder.mode == builder.Mode.ROAD:
		hud.show_road_preview(builder.road_plan(), builder.selection_error())
	elif builder.mode == builder.Mode.UPGRADE:
		hud.show_upgrade_preview(builder.upgrade_plan(), builder.selection_error())
	elif builder.mode == builder.Mode.EXPAND:
		hud.show_expansion_preview(expansion, builder.selection_error())
	if builder.mode in [builder.Mode.BUILD, builder.Mode.ROAD, builder.Mode.MOVE] and builder.selection_error().is_empty():
		hud.set_placement_advice(builder.placement_advice())
	if builder.mode == builder.Mode.VIEW and builder.has_selection:
		var item: int = builder.gridmap.get_cell_item(builder.selected_cell)
		if item != -1:
			var description: String = builder.describe_selected()
			if not hud._service_layer.is_empty():
				var cell := DataStructure.new()
				cell.position = Vector2i(builder.selected_cell.x, builder.selected_cell.z)
				cell.structure = item
				var status: Dictionary = CityServiceView.describe(hud._service_layer, cell, builder.economy, builder.structures)
				if not status.is_empty():
					description = str(CityServiceView.NAMES[hud._service_layer]) + " · " + str(status.message)
			hud.show_inspection(item, description, builder.upgrade_plan())
	elif builder.mode == builder.Mode.DEMOLISH and builder.has_selection:
		var item: int = builder.gridmap.get_cell_item(builder.selected_cell)
		if item != -1:
			hud.show_sale_preview(item)
			hud.set_placement_advice(builder.sale_advice())
	_check_story()


func _open_menu() -> void:
	_set_photo(false)
	_menu_open = true
	_set_sculpt(false)
	_set_decor(false)
	if _flat_simulator_menu:
		get_viewport().disable_3d = true
	hud.cancel_confirmation()
	_story_open = false
	hud.hide_story()
	builder.input_enabled = false
	builder.simulation_enabled = false
	view.input_enabled = false
	view.reset_gestures()
	if builder.mode != builder.Mode.VIEW:
		builder.cancel_selection()
	builder.life.active = false
	builder.feedback.set_animation_active(false)
	if _started:
		hud.select_play_mode(builder.active_slot)
	hud.show_menu(_started, builder.active_slot, _slots.availability())
	service_overlay.update_view("", builder.map, builder.economy, builder.structures)
	$AudioStreamPlayer.stream_paused = true
	Audio.clear()


func _start() -> void:
	if _flat_simulator_menu:
		get_viewport().disable_3d = false
	if is_instance_valid(_showcase):
		remove_child(_showcase)
		_showcase.queue_free()
		_showcase = null
	_started = true
	_menu_open = false
	hud.hide_menu()
	# The sky may have been created after our settings were first applied.
	var daylight: Node = _daylight()
	if daylight != null and "auto_cycle" in daylight and not hud.is_photo():
		daylight.set("auto_cycle", bool(settings.auto_cycle))
	_sync_activity()
	_refresh()


func _sync_activity() -> void:
	var active: bool = _started and not _menu_open and not _story_open and not _backgrounded and not hud._dialog.visible
	Audio.set_suspended(_backgrounded)
	if active and Audio.enabled and DisplayServer.get_name() != "headless" and not $AudioStreamPlayer.playing:
		$AudioStreamPlayer.play()
	$AudioStreamPlayer.stream_paused = not active or not Audio.enabled or float(settings.ambience) <= 0.001
	# Photo mode: the camera moves freely, but taps never select or build.
	builder.input_enabled = active and not hud.is_photo()
	builder.simulation_enabled = active
	view.input_enabled = active
	builder.life.active = active
	builder.feedback.set_animation_active(active)
	if not active:
		view.reset_gestures()
		builder._elapsed = 0.0


func _check_story() -> void:
	if not _started or _menu_open or _story_open or hud._dialog.visible:
		return
	var story: Dictionary = CityScenario.next_story(builder.map)
	if story.is_empty():
		return
	_story_open = true
	hud.set_service_layer("")
	service_overlay.visible = false
	_sync_activity()
	hud.show_story(story)


func _action(action: String) -> void:
	if hud._dialog.visible and action != "menu":
		return
	if _story_open and action not in ["story_continue", "story_pause"]:
		return
	if action == "terrain" or action.begins_with("sculpt_"):
		_sculpt_action(action)
		return
	if action == "decor" or action.begins_with("decor_"):
		_decor_action(action)
		return
	if action.begins_with("photo"):
		_photo_action(action)
		return
	if action in ["settings", "settings_close", "toggle_auto_cycle", "quality_0", "quality_1"]:
		_settings_action(action)
		return
	if action in ["stats", "stats_close"]:
		if action == "stats_close" or hud.stats_visible():
			hud.set_stats_visible(false)
		elif _started and not _menu_open and not _backgrounded and builder.mode == builder.Mode.VIEW:
			hud.set_stats_visible(true)
			hud.update_stats(builder.map, builder.economy)
		return
	if action.begins_with("growth_"):
		_choose_growth(action.trim_prefix("growth_"))
		return
	if action in ["neighborhood", "project_close", "project_place"]:
		if not _started or _menu_open or _backgrounded or builder.mode != builder.Mode.VIEW:
			return
		if action != "project_place":
			hud.set_project_visible(action == "neighborhood" and not hud._project_panel.visible)
			return
		var suggestion: Dictionary = CityNeighborhood.suggest(builder.snapshot(), builder.economy, builder.structures)
		if suggestion.has("index"):
			_project_placement = true
			builder.show_suggestion(int(suggestion.index), suggestion.cell)
			view.focus_cell(suggestion.cell, builder.feedback.reduced_motion)
		elif bool(suggestion.get("inspect", false)):
			builder.selected_cell = Vector3i(suggestion.cell.x, 0, suggestion.cell.y)
			builder.has_selection = true
			builder.selection_changed.emit()
			view.focus_cell(suggestion.cell, builder.feedback.reduced_motion)
		else:
			hud.show_notice(str(suggestion.get("message", "Chưa có vị trí phù hợp.")))
		return
	if action == "services" or action.begins_with("service_"):
		if not _started or _menu_open or _backgrounded or builder.mode != builder.Mode.VIEW:
			return
		var layer: String = "roads" if action == "services" else action.trim_prefix("service_")
		if layer == "close" or (action == "services" and not hud._service_layer.is_empty()):
			layer = ""
		if layer.is_empty() or CityServiceView.LAYERS.has(layer):
			hud.set_service_layer(layer)
			builder.life.set_markers_visible(layer.is_empty())
			_refresh()
		return
	for prefix: String in ["new_", "create_", "open_"]:
		if action.begins_with(prefix) and CitySlots.MODES.has(action.trim_prefix(prefix)):
			var play_mode: String = action.trim_prefix(prefix)
			if prefix == "new_":
				_request_new_city(play_mode)
			else:
				_enter_city(play_mode, prefix == "create_")
			return
	match action:
		"toggle_sound":
			Audio.enabled = hud._sound_toggle.button_pressed
			$AudioStreamPlayer.stream_paused = not Audio.enabled or not _started or _menu_open or _story_open or _backgrounded or float(settings.ambience) <= 0.001
			var preferences := ConfigFile.new()
			preferences.load(_preferences_path())
			preferences.set_value("audio", "enabled", Audio.enabled)
			DirAccess.make_dir_recursive_absolute(_preferences_path().get_base_dir())
			if preferences.save(_preferences_path()) != OK:
				hud.show_notice("Chưa lưu được cài đặt âm thanh.")
		"toggle_motion":
			builder.feedback.reduced_motion = hud._motion_toggle.button_pressed
			builder.life.reduced_motion = builder.feedback.reduced_motion
			decor.reduced_motion = builder.feedback.reduced_motion
			if builder.feedback.reduced_motion:
				builder.feedback.clear_effects()
			var preferences := ConfigFile.new()
			preferences.load(_preferences_path())
			preferences.set_value("accessibility", "reduced_motion", builder.feedback.reduced_motion)
			DirAccess.make_dir_recursive_absolute(builder.save_path.get_base_dir())
			if preferences.save(builder.save_path.get_base_dir().path_join("preferences.cfg")) != OK:
				hud.show_notice("Chưa lưu được cài đặt chuyển động.")
		"story_continue":
			if not _story_open or not builder.acknowledge_story(hud._story_id):
				return
			_story_open = false
			hud.hide_story()
			_sync_activity()
			_refresh()
		"story_pause":
			builder.save_city()
			_open_menu()
		"mission":
			if builder.map.is_creative():
				hud._toggle_details()
				return
			var options: Array[Dictionary] = CityGrowthChoices.options(builder.snapshot(), builder.economy, builder.structures)
			if options.size() >= 2 and _started and not _menu_open and not _backgrounded:
				builder.cancel_selection()
				hud.show_growth(options)
				return
			var suggestion: Dictionary = CityGuide.suggest(builder.snapshot(), builder.economy, builder.structures)
			if suggestion.has("index"):
				builder.show_suggestion(int(suggestion.index), suggestion.cell)
				view.focus_cell(suggestion.cell, builder.feedback.reduced_motion)
			elif builder.economy.connected_roads.is_empty():
				hud.open_category(hud._mission_category)
			hud.show_notice(str(suggestion.get("message", "")))
		"confirm": builder.confirm_selection()
		"rotate": builder.rotate_selection()
		"cancel": builder.cancel_selection()
		"demolish": builder.set_mode(builder.Mode.DEMOLISH)
		"road": builder.begin_road()
		"move": builder.begin_move()
		"upgrade": builder.begin_upgrade()
		"land":
			if builder.mode == builder.Mode.EXPAND:
				return
			_land_camera = {"position": view.camera_position, "rotation": view.camera_rotation, "zoom": view.zoom}
			hud._hide_details()
			builder.begin_expansion()
			var plan: Dictionary = CityDevelopment.expansion_plan(builder.map)
			var bounds: Rect2i = CityDevelopment.bounds(int(plan.next_tier))
			var corners: Array[Vector3i] = [Vector3i(bounds.position.x, 0, bounds.position.y), Vector3i(bounds.end.x - 1, 0, bounds.end.y - 1)]
			view.frame_cells(corners, true)
		"save": builder.save_city()
		"load": _enter_city(builder.active_slot, false)
		"continue": _enter_city(hud.selected_play_mode, false)
		"camera_rotate": view.rotate_camera()
		"camera_center": view.frame_cells(builder.gridmap.get_used_cells(), builder.feedback.reduced_motion)
		"menu": _open_menu()
		"resume": _start()
		"new": _request_new_city(hud.selected_play_mode)
		"new_confirmed": _enter_city("campaign", true)
		"sample": _request_new_city("showcase")
		"sample_confirmed": _enter_city("showcase", true)


func _choose_growth(kind: String) -> void:
	if not _started or _menu_open or _backgrounded or builder.mode != builder.Mode.VIEW or not hud._growth_panel.visible:
		return
	if kind == "close":
		hud.set_growth_visible(false)
		return
	var shown: Dictionary = {}
	for option: Dictionary in hud._growth_panel.choices:
		if option.kind == kind:
			shown = option
	if shown.is_empty():
		return
	var fresh: Array[Dictionary] = CityGrowthChoices.options(builder.snapshot(), builder.economy, builder.structures)
	if not fresh.has(shown):
		_refresh()
		hud.show_notice("Thành phố đã thay đổi. Hãy xem lại phương án.")
		return
	hud.set_growth_visible(false)
	match kind:
		"build":
			builder.show_suggestion(int(shown.index), shown.cell)
			view.focus_cell(shown.cell, builder.feedback.reduced_motion)
		"upgrade":
			builder.selected_cell = Vector3i(shown.cell.x, 0, shown.cell.y)
			builder.has_selection = true
			builder.begin_upgrade()
			view.focus_cell(shown.cell, builder.feedback.reduced_motion)
		"land":
			_action("land")


func _request_new_city(play_mode: String) -> void:
	if bool(_slots.availability().get(play_mode, false)):
		hud.confirm_action("create_" + play_mode, "Tạo lại %s? Thành phố trong ô lưu %s sẽ được thay thế." % [CitySlots.NAMES[play_mode], CitySlots.NAMES[play_mode]])
	else:
		_enter_city(play_mode, true)


func _enter_city(play_mode: String, create_new: bool) -> void:
	if not builder.switch_city(play_mode, _slots.path_for(play_mode), create_new):
		return
	hud.select_play_mode(play_mode)
	var preferences := ConfigFile.new()
	preferences.load(_preferences_path())
	preferences.set_value("play", "last_mode", play_mode)
	if preferences.save(_preferences_path()) != OK:
		hud.show_notice("Đã lưu thành phố; chưa nhớ được chế độ vừa chọn.")
	view.frame_cells(builder.gridmap.get_used_cells(), true)
	_start()


func _preferences_path() -> String:
	return _slots.path_for("campaign").get_base_dir().path_join("preferences.cfg")


func _restore_land_camera() -> void:
	if _land_camera.is_empty():
		return
	view.camera_position = _land_camera.position
	view.camera_rotation = _land_camera.rotation
	view.set_zoom(float(_land_camera.zoom))
	if builder.feedback.reduced_motion:
		view.position = view.camera_position
		view.rotation_degrees = view.camera_rotation
		view.camera.position = Vector3(0, 0, view.zoom)
	_land_camera.clear()


func _input(_event: InputEvent) -> void:
	_check_ios_resume()


func _check_ios_resume() -> void:
	var marker := OS.get_environment("CITY_IOS_RESUME")
	if marker == _ios_resume:
		return
	_ios_resume = marker
	# Some iOS runs stop drawing without delivering a Godot focus-out.
	# Clear pending gestures before the next input can commit a stale edit.
	if not _backgrounded:
		_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		builder._autosave()
		_notification(NOTIFICATION_APPLICATION_FOCUS_IN)


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_backgrounded = true
		hud.cancel_confirmation()
		Audio.set_suspended(true)
		$AudioStreamPlayer.stream_paused = true
		hud.set_project_visible(false)
		hud.set_service_layer("")
		service_overlay.visible = false
		view.reset_gestures()
		if builder.mode != builder.Mode.VIEW:
			builder.cancel_selection()
		builder.simulation_enabled = false
		builder.input_enabled = false
		view.input_enabled = false
		builder.life.active = false
		builder.feedback.set_animation_active(false)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_backgrounded = false
		builder._elapsed = 0.0
		_sync_activity()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		builder._autosave()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if hud._dialog.visible:
			hud.cancel_confirmation()
			return
		if hud.settings_visible():
			_action("settings_close")
			return
		if hud.is_photo():
			_set_photo(false)
			return
		if decor.active:
			_set_decor(false)
			return
		if hud._growth_panel.visible:
			hud.set_growth_visible(false)
			return
		if _started and not _menu_open:
			builder._autosave()
			_open_menu()


# --- Terrain sculpting ---------------------------------------------------------------

func _setup_sculpt() -> void:
	sculpt = CitySculpt.new()
	sculpt.name = "Sculpt"
	add_child(sculpt)
	sculpt.terrain = builder.terrain
	sculpt.materials = [builder.terrain.land_material, _plot_material]
	sculpt.screen_ground = builder.screen_ground
	view.terrain = builder.terrain
	# One-finger strokes go to whichever brush is open: land or trees.
	view.sculpt_started.connect(func(at: Vector2) -> void:
		if decor.active:
			decor.begin_stroke(builder.screen_ground(at))
		else:
			sculpt.begin_stroke(builder.screen_ground(at))
	)
	view.sculpt_moved.connect(func(at: Vector2) -> void:
		if decor.active:
			decor.move_stroke(builder.screen_ground(at))
		else:
			sculpt.move_stroke(builder.screen_ground(at))
	)
	view.sculpt_hovered.connect(func(at: Vector2) -> void:
		if decor.active:
			decor.hover(builder.screen_ground(at))
		else:
			sculpt.hover(builder.screen_ground(at))
	)
	view.sculpt_ended.connect(_on_sculpt_ended)
	sculpt.state_changed.connect(_sync_sculpt)
	hud.water_level_requested.connect(_on_water_requested)


func _set_sculpt(enabled: bool) -> void:
	if sculpt == null or enabled == sculpt.active:
		return
	view.reset_gestures()
	if enabled:
		_set_decor(false)
		builder.cancel_selection()
		sculpt.reduced_motion = builder.feedback.reduced_motion
		sculpt.enter()
	else:
		sculpt.exit()
	hud.set_sculpt(enabled)
	_refresh()
	if enabled:
		_sync_sculpt()
		_show_sculpt_coach()


func _sculpt_action(action: String) -> void:
	if not _started or _menu_open or _backgrounded:
		return
	if action == "terrain":
		if builder.mode == builder.Mode.VIEW:
			_set_sculpt(true)
			_sculpt_feedback("sounds/toggle.ogg", 1.0)
		return
	if not sculpt.active:
		return
	if action == "sculpt_done":
		_set_sculpt(false)
		_sculpt_feedback("sounds/toggle.ogg", 0.85)
	elif action == "sculpt_undo":
		if sculpt.undo():
			builder._mark_dirty()
			_sculpt_feedback("sounds/rotate.ogg", 0.9)
			hud.show_notice("Đã hoàn tác")
	elif action == "sculpt_water_up" or action == "sculpt_water_down":
		var step: float = CitySculpt.WATER_STEP * (1.0 if action == "sculpt_water_up" else -1.0)
		_on_water_requested(builder.terrain.water_level + step, true)
	else:
		for prefix: String in ["sculpt_tool_", "sculpt_size_", "sculpt_strength_"]:
			if action.begins_with(prefix) and action.trim_prefix(prefix).is_valid_int():
				var value: int = action.trim_prefix(prefix).to_int()
				match prefix:
					"sculpt_tool_": sculpt.set_tool(value)
					"sculpt_size_": sculpt.set_size(value)
					_: sculpt.set_strength(value)
				_refresh()
				_sculpt_feedback("sounds/toggle.ogg", 1.15)


func _on_sculpt_ended(interrupted: bool) -> void:
	if decor.active:
		_on_decor_ended(interrupted)
		return
	var tool: int = sculpt.tool
	if sculpt.end_stroke(interrupted):
		builder._mark_dirty()
		hud.hide_coach()
		var pitch: float = 1.35 if tool == CitySculpt.Tool.RAISE else (0.75 if tool in [CitySculpt.Tool.LOWER, CitySculpt.Tool.WATER] else 1.05)
		Audio.play("sounds/placement-c.ogg", -30.0, pitch)


func _on_water_requested(value: float, committed: bool) -> void:
	if not sculpt.active or sculpt.tool != CitySculpt.Tool.LEVEL:
		return
	var message: String = sculpt.preview_water(value, _built_cells())
	if not message.is_empty():
		hud.show_notice(message)
		CityFeedback.haptic(30)
	if committed and sculpt.commit_water():
		builder._mark_dirty()
		_sculpt_feedback("sounds/placement-d.ogg", 0.7)
	_sync_sculpt()


func _built_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector3i in builder.gridmap.get_used_cells():
		cells.append(Vector2i(cell.x, cell.z))
	return cells


func _sync_sculpt() -> void:
	view.sculpting = sculpt.active or decor.active
	hud.update_sculpt({"tool": sculpt.tool, "size": sculpt.size_index, "strength": sculpt.strength_index,
		"undo": sculpt.undo_count if sculpt.can_undo() else 0, "water": builder.terrain.water_level,
		"safe_water": sculpt.safe_water_limit(_built_cells())})


## Soft click and a light tap for every sculpt control.
func _sculpt_feedback(_sound: String, _pitch: float) -> void:
	# The button itself clicks (HUD press feedback); keep only the tap here.
	CityFeedback.haptic(10)


## First visit only: a coach card that fades by itself and never takes touches.
func _show_sculpt_coach(hint: String = "sculpt") -> void:
	var preferences := ConfigFile.new()
	preferences.load(_preferences_path())
	if bool(preferences.get_value("hints", hint, false)):
		return
	hud.show_coach()
	preferences.set_value("hints", hint, true)
	DirAccess.make_dir_recursive_absolute(_preferences_path().get_base_dir())
	preferences.save(_preferences_path())


func _on_world_tapped(at: Vector2) -> void:
	if not hud.is_photo():
		builder.preview_at_screen(at)


## Per-city extras that follow the map: painted decorations and the stats history.
func _sync_city_extras() -> void:
	var map_id: int = builder.map.get_instance_id()
	if map_id != _decor_map_id:
		_decor_map_id = map_id
		decor.import_bytes(builder.map.decorations)
		_last_cycle = builder.map.cycle_seconds
		if builder.map.history.is_empty():
			CityStats.record(builder.map, builder.economy)
	elif builder.map.cycle_seconds == 0 and _last_cycle > 0:
		# One sample per 10-second budget cycle.
		CityStats.record(builder.map, builder.economy)
	_last_cycle = builder.map.cycle_seconds
	if hud.stats_visible():
		hud.update_stats(builder.map, builder.economy)


func _process(delta: float) -> void:
	_check_ios_resume()
	# Ambience follows the player's volume and the sky: quieter at night.
	var player: AudioStreamPlayer = $AudioStreamPlayer
	var night: float = 0.0
	var daylight: Node = _daylight()
	if daylight != null and daylight.has_method("night_amount"):
		night = clampf(float(daylight.call("night_amount")), 0.0, 1.0)
	var target: float = AMBIENCE_DB + linear_to_db(maxf(float(settings.ambience), 0.001)) + NIGHT_HUSH_DB * night
	player.volume_db = lerpf(player.volume_db, target, 1.0 - exp(-2.0 * minf(delta, 0.1)))


## The world branch's CityDaylight ($Daylight), when this build has one.
func _daylight() -> Node:
	if not is_instance_valid(_daylight_node):
		_daylight_node = get_node_or_null("Daylight")
	return _daylight_node


func _sync_markers() -> void:
	var calm: bool = not hud._scenic and not hud.is_photo() and not decor.active
	builder.life.set_markers_visible(calm and hud._service_layer.is_empty())
	$CityEntrance.visible = not hud._scenic and not hud.is_photo()


# --- Trees and gardens -----------------------------------------------------------------

func _setup_decor() -> void:
	decor = CityDecorations.new()
	add_child(decor)
	decor.attach(builder.terrain)
	decor.materials = [builder.terrain.land_material]
	decor.screen_ground = builder.screen_ground
	decor.site_ok = func(cell: Vector2i) -> bool:
		return CityDevelopment.owns(builder.map, cell) and builder.gridmap.get_cell_item(Vector3i(cell.x, 0, cell.y)) == GridMap.INVALID_CELL_ITEM
	decor.reduced_motion = builder.feedback.reduced_motion
	decor.state_changed.connect(_sync_decor)


func _set_decor(enabled: bool) -> void:
	if decor == null or enabled == decor.active:
		return
	view.reset_gestures()
	if enabled:
		_set_sculpt(false)
		builder.cancel_selection()
		decor.reduced_motion = builder.feedback.reduced_motion
		decor.enter()
	else:
		decor.exit()
	hud.set_decor(enabled)
	_refresh()
	_sync_markers()
	if enabled:
		_sync_decor()
		_show_sculpt_coach("decor")


func _decor_action(action: String) -> void:
	if not _started or _menu_open or _backgrounded:
		return
	if action == "decor":
		if builder.mode == builder.Mode.VIEW:
			_set_decor(not decor.active)
		return
	if not decor.active:
		return
	if action == "decor_done":
		_set_decor(false)
	elif action == "decor_undo":
		if decor.undo():
			_store_decor(true)
			hud.show_notice("Đã hoàn tác")
	else:
		for prefix: String in ["decor_brush_", "decor_size_", "decor_density_"]:
			if action.begins_with(prefix) and action.trim_prefix(prefix).is_valid_int():
				var value: int = action.trim_prefix(prefix).to_int()
				match prefix:
					"decor_brush_": decor.set_brush(value)
					"decor_size_": decor.set_size(value)
					_: decor.set_density(value)
				CityFeedback.haptic(10)


func _on_decor_ended(interrupted: bool) -> void:
	var brush: int = decor.brush
	if decor.end_stroke(interrupted):
		_store_decor(true)
		hud.hide_coach()
		Audio.play("sounds/placement-b.ogg" if brush != CityDecorations.Brush.ERASE else "sounds/removal-b.ogg", -28.0, 1.45 if brush != CityDecorations.Brush.ERASE else 1.1)
		if decor.count() >= CityDecorations.CAP:
			hud.show_notice("Đã đủ %d cây, hoa. Xóa bớt để trồng thêm." % CityDecorations.CAP)


## Write the painted decorations back into the city (saved with it).
func _store_decor(edited: bool) -> void:
	builder.map.decorations = decor.export_bytes()
	if edited:
		builder._mark_dirty()


## Something was built: decorations leave the cells it now uses.
func _clear_built_decor() -> void:
	if decor == null or decor.count() == 0:
		return
	var taken := func(cell: Vector2i) -> bool:
		return builder.gridmap.get_cell_item(Vector3i(cell.x, 0, cell.y)) != GridMap.INVALID_CELL_ITEM
	if decor.clear_cells(taken) > 0:
		_store_decor(false)


func _sync_decor() -> void:
	view.sculpting = sculpt.active or decor.active
	hud.update_decor({"brush": decor.brush, "size": decor.size_index, "density": decor.density_index,
		"undo": decor.undo_count, "count": decor.count()})


# --- Photo mode ------------------------------------------------------------------------

func _photo_action(action: String) -> void:
	match action:
		"photo": _set_photo(not hud.is_photo())
		"photo_exit": _set_photo(false)
		"photo_capture":
			if hud.is_photo():
				_capture_photo()
		_:
			if action.begins_with("photo_weather_") and hud.is_photo():
				var kind: String = action.trim_prefix("photo_weather_")
				var daylight: Node = _daylight()
				if daylight != null and kind in ["clear", "cloudy", "rain"] and daylight.has_method("set_weather"):
					daylight.call("set_weather", kind)
					hud.set_photo_weather(kind)


func _set_photo(enabled: bool) -> void:
	if enabled == hud.is_photo():
		return
	if enabled:
		if not _started or _menu_open or _backgrounded or _story_open or builder.mode != builder.Mode.VIEW:
			return
		_set_sculpt(false)
		_set_decor(false)
		builder.cancel_selection()
		_photo_camera = {"position": view.camera_position, "rotation": view.camera_rotation, "zoom": view.zoom}
		var sky: Dictionary = {}
		var daylight: Node = _daylight()
		_photo_sky.clear()
		if daylight != null and "hour" in daylight and "auto_cycle" in daylight:
			_photo_sky = {"hour": float(daylight.get("hour")), "auto_cycle": bool(daylight.get("auto_cycle")), "weather": str(daylight.get("weather"))}
			daylight.set("auto_cycle", false)
			sky = {"hour": _photo_sky.hour, "weather": _photo_sky.weather}
		view.photo_mode = true
		hud.set_photo(true, sky)
	else:
		hud.set_photo(false)
		view.photo_mode = false
		if not _photo_camera.is_empty():
			view.stop_motion()
			view.camera_position = _photo_camera.position
			view.camera_rotation = _photo_camera.rotation
			view.set_zoom(float(_photo_camera.zoom))
			_photo_camera.clear()
		var daylight: Node = _daylight()
		if daylight != null and not _photo_sky.is_empty():
			if daylight.has_method("set_weather"):
				daylight.call("set_weather", str(_photo_sky.weather))
			if daylight.has_method("set_hour"):
				daylight.call("set_hour", float(_photo_sky.hour))
			daylight.set("auto_cycle", bool(_photo_sky.auto_cycle))
		_photo_sky.clear()
	view.reset_gestures()
	_sync_activity()
	_sync_markers()
	CityFeedback.haptic(10)


func _on_photo_hour(hour: float) -> void:
	var daylight: Node = _daylight()
	if hud.is_photo() and daylight != null and daylight.has_method("set_hour"):
		daylight.call("set_hour", clampf(hour, 0.0, 24.0))


## Photos go next to the saves: <save dir>/photos/thanh-pho-YYYYMMDD-HHMMSS.png.
func photo_directory() -> String:
	return _slots.path_for("campaign").get_base_dir().path_join("photos")


func _capture_photo() -> void:
	hud.set_photo_controls(false)
	var image: Image = null
	if DisplayServer.get_name() != "headless":
		# Two drawn frames: the controls are gone from the picture.
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		image = get_viewport().get_texture().get_image()
	var saved: String = ""
	if image != null and not image.is_empty():
		DirAccess.make_dir_recursive_absolute(photo_directory())
		var stamp: Dictionary = Time.get_datetime_dict_from_system()
		var path: String = photo_directory().path_join("thanh-pho-%04d%02d%02d-%02d%02d%02d.png" % [stamp.year, stamp.month, stamp.day, stamp.hour, stamp.minute, stamp.second])
		if image.save_png(path) == OK:
			saved = path
	hud.set_photo_controls(true)
	if saved.is_empty():
		hud.show_notice("Chưa chụp được ảnh. Hãy thử lại.")
		return
	hud.flash()
	Audio.play("sounds/rotate.ogg", -18.0, 1.5)
	CityFeedback.haptic(20)
	hud.show_notice("Đã lưu ảnh vào thư mục Ảnh của trò chơi")


# --- Settings --------------------------------------------------------------------------

func _load_settings(preferences: ConfigFile) -> void:
	var auto: Variant = preferences.get_value("display", "auto_cycle", true)
	settings.auto_cycle = auto if auto is bool else true
	for key: String in ["effects", "ambience"]:
		var amount: Variant = preferences.get_value("audio", key + "_volume", 1.0)
		settings[key] = clampf(float(amount), 0.0, 1.0) if (amount is float or amount is int) else 1.0
	var quality: Variant = preferences.get_value("graphics", "quality", QUALITY_NAMES[0])
	settings.quality = maxi(0, QUALITY_NAMES.find(str(quality)))


func _save_settings() -> void:
	var preferences := ConfigFile.new()
	preferences.load(_preferences_path())
	preferences.set_value("display", "auto_cycle", bool(settings.auto_cycle))
	preferences.set_value("audio", "effects_volume", snappedf(float(settings.effects), 0.01))
	preferences.set_value("audio", "ambience_volume", snappedf(float(settings.ambience), 0.01))
	preferences.set_value("graphics", "quality", QUALITY_NAMES[int(settings.quality)])
	DirAccess.make_dir_recursive_absolute(_preferences_path().get_base_dir())
	if preferences.save(_preferences_path()) != OK:
		hud.show_notice("Chưa lưu được cài đặt.")


## Push settings into audio, renderer, sky and HUD.
func _apply_settings() -> void:
	Audio.effects_volume = float(settings.effects)
	var saver: bool = int(settings.quality) == 1
	if not _flat_simulator_menu:
		# "Tiết kiệm pin": no shadows, no MSAA, a lighter 3D resolution and 30 fps.
		$Sun.shadow_enabled = not saver
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED if saver else _default_msaa
		get_viewport().scaling_3d_scale = minf(0.8, _default_scale) if saver else _default_scale
		Engine.max_fps = 30 if saver else _default_fps
	decor.shadows = not saver
	var daylight: Node = _daylight()
	if daylight != null and "auto_cycle" in daylight and not hud.is_photo():
		daylight.set("auto_cycle", bool(settings.auto_cycle))
	if is_node_ready() or hud.is_node_ready():
		hud.sync_settings({"auto_cycle": settings.auto_cycle, "effects": settings.effects, "ambience": settings.ambience,
			"quality": settings.quality, "daylight": daylight != null})
	if is_node_ready():
		_sync_activity()


func _settings_action(action: String) -> void:
	match action:
		"settings":
			_apply_settings()
			hud.set_settings_visible(true)
		"settings_close":
			hud.set_settings_visible(false)
		"toggle_auto_cycle":
			settings.auto_cycle = hud._auto_cycle_toggle.button_pressed
			_apply_settings()
			_save_settings()
		"quality_0", "quality_1":
			settings.quality = int(action.trim_prefix("quality_"))
			_apply_settings()
			_save_settings()


func _on_volume(channel: String, amount: float, committed: bool) -> void:
	if not channel in ["effects", "ambience"]:
		return
	settings[channel] = clampf(amount, 0.0, 1.0)
	Audio.effects_volume = float(settings.effects)
	if channel == "ambience" and _started:
		$AudioStreamPlayer.stream_paused = not Audio.enabled or not _started or _menu_open or _story_open or _backgrounded or float(settings.ambience) <= 0.001
	if committed:
		_save_settings()
		if channel == "effects":
			Audio.ui_click()
