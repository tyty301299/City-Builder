extends Node3D

@onready var builder: Node3D = $Builder
@onready var view: Node3D = $View
@onready var hud: CanvasLayer = $CanvasLayer
var _started: bool = false
var _menu_open: bool = true
var _backgrounded: bool = false
var _story_open: bool = false


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		$AudioStreamPlayer.play()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--save-dir="):
			builder.save_path = argument.trim_prefix("--save-dir=").path_join("city-v1.json")
	hud.initialize(builder.structures)
	var preferences := ConfigFile.new()
	if preferences.load(builder.save_path.get_base_dir().path_join("preferences.cfg")) == OK:
		var reduced: Variant = preferences.get_value("accessibility", "reduced_motion", false)
		builder.feedback.reduced_motion = reduced if reduced is bool else false
	hud._motion_toggle.set_pressed_no_signal(builder.feedback.reduced_motion)
	builder.life.reduced_motion = builder.feedback.reduced_motion
	view.world_tapped.connect(builder.preview_at_screen)
	hud.structure_selected.connect(builder.select_structure)
	hud.action_requested.connect(_action)
	builder.changed.connect(_refresh)
	builder.selection_changed.connect(_refresh)
	builder.notice.connect(hud.show_notice)
	_refresh()
	_open_menu()


func _refresh() -> void:
	hud.update_city(builder.map.cash, builder.index, builder.mode, builder.selection_error())
	hud.update_metrics(builder.map, builder.economy)
	if builder.mode == builder.Mode.BUILD and builder.selection_error().is_empty():
		hud.set_placement_advice(builder.placement_advice())
	if builder.mode == builder.Mode.VIEW and builder.has_selection:
		var item: int = builder.gridmap.get_cell_item(builder.selected_cell)
		if item != -1:
			hud.show_inspection(item, builder.describe_selected())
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
	view.gesture.reset()
	builder.life.active = false
	builder.feedback.set_animation_active(false)
	hud.show_menu(_started, FileAccess.file_exists(builder.save_path) or FileAccess.file_exists(builder.save_path + ".bak"))


func _start() -> void:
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
		view.gesture.reset()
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
	match action:
		"toggle_motion":
			builder.feedback.reduced_motion = hud._motion_toggle.button_pressed
			builder.life.reduced_motion = builder.feedback.reduced_motion
			if builder.feedback.reduced_motion:
				builder.feedback.clear_effects()
			var preferences := ConfigFile.new()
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
		"save": builder.save_city()
		"load": hud.confirm_action("continue", "Mở bản đã lưu? Những thay đổi chưa lưu sẽ được thay thế.")
		"continue":
			if builder.load_city():
				_start()
		"camera_rotate": view.rotate_camera()
		"camera_center": view.center_camera()
		"menu": _open_menu()
		"resume": _start()
		"new": hud.confirm_action("new_confirmed", "Bắt đầu thành phố mới? Bản lưu hiện tại sẽ được thay thế khi lưu thành phố mới.")
		"new_confirmed":
			builder.new_city()
			view.center_camera()
			_start()

		"sample":
			if _started:
				hud.confirm_action("sample_confirmed", "Mở thành phố mẫu? Những thay đổi chưa lưu sẽ được thay thế.")
			else:
				_action("sample_confirmed")
		"sample_confirmed":
			builder.load_sample()
			view.center_camera()
			_start()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_backgrounded = true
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
