extends Node
## Native captures use the earned checkpoint; all edits stay in this fixture.

var _game: Node3D
var _base: DataMap


func _ready() -> void:
	var directory: String = ProjectSettings.globalize_path("res://build/evidence/growth-choices")
	DirAccess.make_dir_recursive_absolute(directory)
	_game = preload("res://scenes/main.tscn").instantiate()
	_game.get_node("Builder").save_path = directory.path_join("fixture/city-v1.json")
	add_child(_game)
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://build/evidence/investment-qa/comparison.json"))
	if not source is Dictionary:
		push_error("FAIL: run game checks to generate the growth checkpoint first")
		get_tree().quit(2)
		return
	_base = SaveStore.decode(source.shared_checkpoint, _game.builder.structures)
	if _base == null:
		push_error("FAIL: growth checkpoint is invalid")
		get_tree().quit(2)
		return
	Audio.enabled = false
	for node: Node in [_game.builder, _game.builder.life, _game.builder.life.traffic]:
		node.set_process(false)
	for phase: String in ["choices", "upgrade", "build", "land", "unaffordable"]:
		_prepare(phase)
		for frame: int in range(12):
			await get_tree().process_frame
		var captured: bool = false
		for attempt: int in range(3):
			_restore_ui(phase)
			# GridMap and Control layout flush deferred updates between frames.
			await get_tree().process_frame
			await get_tree().process_frame
			_game.hud._toast.hide()
			RenderingServer.force_draw(false)
			if (phase == "choices" and not _game.hud._growth_panel.visible) or (phase != "choices" and _game.builder.mode == _game.builder.Mode.VIEW):
				continue
			if _game.builder.gridmap.get_meshes().is_empty():
				continue
			var error: Error = get_viewport().get_texture().get_image().save_png(directory.path_join(phase + ".png"))
			if error == OK:
				captured = true
				break
		if not captured:
			push_error("FAIL: growth capture has the wrong state: " + phase)
			get_tree().quit(2)
			return
	_game.builder._dirty = false
	_game.builder._save_debounce.stop()
	print("GROWTH NATIVE CHECKS: choices, three previews and insufficient funds rendered")
	get_tree().quit()


func _prepare(phase: String) -> void:
	_game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_game.builder._apply_map(_base.duplicate(true))
	if phase == "unaffordable":
		_game.builder.map.cash = 169
	_game._start()
	_game.view.frame_cells(_game.builder.gridmap.get_used_cells(), true)
	_restore_ui(phase)


func _restore_ui(phase: String) -> void:
	_game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	if phase == "choices" and _game.hud._growth_panel.visible:
		return
	if phase != "choices" and _game.builder.mode != _game.builder.Mode.VIEW:
		return
	_game._action("mission")
	if phase != "choices":
		_game.hud._growth_panel.buttons["upgrade" if phase == "unaffordable" else phase].pressed.emit()
