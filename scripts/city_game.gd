extends Node3D

@onready var builder: Node3D = $Builder
@onready var view: Node3D = $View
@onready var hud: CanvasLayer = $CanvasLayer
var _started: bool = false
var _menu_open: bool = true
var _backgrounded: bool = false
var _story_open: bool = false
var _showcase: GridMap
var _slots: CitySlots
var _plot_material: ShaderMaterial
var _land_camera: Dictionary = {}
var _previous_edit_mode: int = 0


func _ready() -> void:
	_plot_material = (($Ground.mesh as PlaneMesh).material as ShaderMaterial).duplicate() as ShaderMaterial
	$Ground.material_override = _plot_material
	if DisplayServer.get_name() != "headless":
		get_window().title = str(ProjectSettings.get_setting("application/config/name")) + " · " + str(ProjectSettings.get_setting("application/config/version", "0.4.4"))
		$AudioStreamPlayer.play()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--save-dir="):
			builder.save_path = argument.trim_prefix("--save-dir=").path_join("city-v1.json")
	_slots = CitySlots.new(builder.save_path)
	hud.initialize(builder.structures)
	var preferences := ConfigFile.new()
	if preferences.load(builder.save_path.get_base_dir().path_join("preferences.cfg")) == OK:
		var reduced: Variant = preferences.get_value("accessibility", "reduced_motion", false)
		builder.feedback.reduced_motion = reduced if reduced is bool else false
		var last_mode: Variant = preferences.get_value("play", "last_mode", "campaign")
		if last_mode is String and CitySlots.MODES.has(last_mode):
			hud.select_play_mode(last_mode)
	hud._motion_toggle.set_pressed_no_signal(builder.feedback.reduced_motion)
	builder.life.reduced_motion = builder.feedback.reduced_motion
	view.world_tapped.connect(builder.preview_at_screen)
	view.framing_requested.connect(_action.bind("camera_center"))
	view.road_started.connect(builder.road_stroke_started)
	view.road_updated.connect(builder.road_stroke_updated)
	view.road_canceled.connect(builder.clear_road_preview)
	hud.structure_selected.connect(builder.select_structure)
	hud.action_requested.connect(_action)
	hud.scenic_changed.connect(_on_scenic_changed)
	builder.changed.connect(_refresh)
	builder.selection_changed.connect(_refresh)
	builder.notice.connect(hud.show_notice)
	builder.slot_action_requested.connect(_action)
	_refresh()
	_open_menu()
	_show_menu_city()


func _show_menu_city() -> void:
	# Visual backdrop only: never enters the player's map, economy or save.
	var sample := load("res://sample map/map.res") as DataMap
	if sample == null:
		return
	_showcase = GridMap.new()
	_showcase.name = "MenuShowcase"
	_showcase.mesh_library = builder.gridmap.mesh_library
	_showcase.cell_size = builder.gridmap.cell_size
	_showcase.cell_center_x = false
	_showcase.cell_center_y = false
	_showcase.cell_center_z = false
	add_child(_showcase)
	for cell: DataStructure in sample.structures:
		if cell.structure >= 0 and cell.structure < builder.structures.size() and BuildRules.contains(cell.position):
			_showcase.set_cell_item(Vector3i(cell.position.x, 0, cell.position.y), cell.structure, cell.orientation)
	view.frame_cells(_showcase.get_used_cells(), true)


func _on_scenic_changed(enabled: bool) -> void:
	builder.life.set_markers_visible(not enabled)
	$CityEntrance.visible = not enabled


func _refresh() -> void:
	if _previous_edit_mode == builder.Mode.EXPAND and builder.mode != builder.Mode.EXPAND:
		_restore_land_camera()
	_previous_edit_mode = builder.mode
	view.road_drawing = builder.mode == builder.Mode.ROAD
	$Ground.visible = builder.mode != builder.Mode.VIEW
	var expansion: Dictionary = CityDevelopment.expansion_plan(builder.map)
	_plot_material.set_shader_parameter("owned_half", float(CityDevelopment.plot_size(builder.map.plot_tier)) / 2.0)
	_plot_material.set_shader_parameter("preview_half", float(expansion.new_size if builder.mode == builder.Mode.EXPAND else CityDevelopment.plot_size(builder.map.plot_tier)) / 2.0)
	var inspecting: bool = builder.mode == builder.Mode.VIEW and builder.has_selection and builder.gridmap.get_cell_item(builder.selected_cell) != -1
	hud.update_city(builder.map.cash, builder.index, builder.mode, builder.selection_error(), inspecting, builder.map.is_creative())
	hud.update_metrics(builder.map, builder.economy)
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
			hud.show_inspection(item, builder.describe_selected(), builder.upgrade_plan())
	elif builder.mode == builder.Mode.DEMOLISH and builder.has_selection:
		var item: int = builder.gridmap.get_cell_item(builder.selected_cell)
		if item != -1:
			hud.show_sale_preview(item)
			hud.set_placement_advice(builder.sale_advice())
	_check_story()


func _open_menu() -> void:
	_menu_open = true
	_story_open = false
	hud.hide_story()
	builder.input_enabled = false
	builder.simulation_enabled = false
	view.input_enabled = false
	view.reset_gestures()
	if builder.mode in [builder.Mode.ROAD, builder.Mode.MOVE, builder.Mode.UPGRADE, builder.Mode.EXPAND]:
		builder.cancel_selection()
	builder.life.active = false
	builder.feedback.set_animation_active(false)
	if _started:
		hud.select_play_mode(builder.active_slot)
	hud.show_menu(_started, builder.active_slot, _slots.availability())


func _start() -> void:
	if is_instance_valid(_showcase):
		remove_child(_showcase)
		_showcase.queue_free()
		_showcase = null
	_started = true
	_menu_open = false
	hud.hide_menu()
	_sync_activity()
	_refresh()


func _sync_activity() -> void:
	var active: bool = _started and not _menu_open and not _story_open and not _backgrounded
	builder.input_enabled = active
	builder.simulation_enabled = active
	view.input_enabled = active
	builder.life.active = active
	builder.feedback.set_animation_active(active)
	if not active:
		view.reset_gestures()
		builder._elapsed = 0.0


func _check_story() -> void:
	if not _started or _menu_open or _story_open:
		return
	var story: Dictionary = CityScenario.next_story(builder.map)
	if story.is_empty():
		return
	_story_open = true
	_sync_activity()
	hud.show_story(story)


func _action(action: String) -> void:
	if _story_open and action not in ["story_continue", "story_pause"]:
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
		"toggle_motion":
			builder.feedback.reduced_motion = hud._motion_toggle.button_pressed
			builder.life.reduced_motion = builder.feedback.reduced_motion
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


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_backgrounded = true
		view.reset_gestures()
		if builder.mode in [builder.Mode.ROAD, builder.Mode.MOVE, builder.Mode.UPGRADE, builder.Mode.EXPAND]:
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
		if _started and not _menu_open:
			builder._autosave()
			_open_menu()
