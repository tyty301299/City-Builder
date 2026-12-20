class_name TerrainToolsChecks
extends RefCounted
## Terrain tools (Địa hình): natural land for new cities, sculpt strokes and undo,
## touch routing, water level safety, the camera on hills and the HUD panel.

const STEP: float = 1.0 / 30.0
var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	_generator()
	_gestures()
	var game: Node3D = preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/terrain-tools-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await tree.process_frame
	game._action("create_sandbox")
	await tree.process_frame
	if game._story_open:
		game._action("story_continue")
	b.simulation_enabled = false
	_check.call(not b.terrain.is_flat_map() and b.terrain.has_water(), "a new sandbox starts on natural land with a pond")
	await _sculpt_session(game, tree)
	await _hud(game, tree)
	_camera(game)
	game._action("create_campaign")
	await tree.process_frame
	if game._story_open:
		game._action("story_continue")
	b.simulation_enabled = false
	_check.call(not b.terrain.is_flat_map() and absf(b.terrain.cell_height(Vector2i(0, 0))) < 0.001, "a new campaign starts on natural land with a flat entrance")
	_campaign(game)
	game._action("sample_confirmed")
	await tree.process_frame
	_check.call(b.terrain.is_flat_map(), "the sample city stays flat")
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await tree.process_frame


func _generator() -> void:
	var first: PackedFloat32Array = TerrainGen.generate()
	_check.call(first == TerrainGen.generate() and first != TerrainGen.generate(7), "terrain generator is deterministic for a seed")
	var terrain := CityTerrain.new()
	var flat_start: bool = true
	var gentle_plot: bool = true
	var low: bool = true
	var smooth: bool = true
	var border: bool = true
	for seed: int in [TerrainGen.DEFAULT_SEED, 7, 99, 2024]:
		terrain.load_heights(TerrainGen.generate(seed))
		for z: int in range(-6, 7):
			for x: int in range(-7, 8):
				if Vector2(x - clampf(x, -1.0, 1.0), z).length() <= TerrainGen.START_RADIUS - 0.5:
					flat_start = flat_start and terrain.is_flat(Vector2i(x, z), 0.005) and absf(terrain.cell_height(Vector2i(x, z))) < 0.005
		for z: int in range(-8, 8):
			for x: int in range(-8, 8):
				var span: Vector2 = terrain.cell_range(Vector2i(x, z))
				gentle_plot = gentle_plot and span.y - span.x <= 0.15 and span.x >= CityTerrain.DEFAULT_WATER + 0.1 and span.y <= 0.35
		for j: int in range(CityTerrain.SIDE):
			for i: int in range(CityTerrain.SIDE):
				var h: float = terrain.sample(i, j)
				low = low and h <= 2.5 and h >= -1.0
				if i + 1 < CityTerrain.SIDE:
					smooth = smooth and absf(terrain.sample(i + 1, j) - h) <= 0.25
				if j + 1 < CityTerrain.SIDE:
					smooth = smooth and absf(terrain.sample(i, j + 1) - h) <= 0.25
				if i == 0 or j == 0 or i == CityTerrain.SIDE - 1 or j == CityTerrain.SIDE - 1:
					border = border and is_zero_approx(h)
	_check.call(flat_start, "generated land keeps the start area around the entrance road flat")
	_check.call(gentle_plot, "generated land keeps the first 16 x 16 plot gentle, dry and buildable")
	_check.call(low and smooth, "generated hills stay low (under 2.5 m) and smooth")
	_check.call(border, "generated land meets the countryside at ground level on the border")
	terrain.load_heights(TerrainGen.generate())
	var map := DataMap.new()
	map.plot_tier = 0
	var pond_owned: bool = false
	var pond: int = 0
	for z: int in range(-16, 16):
		for x: int in range(-16, 16):
			if terrain.is_water_cell(Vector2i(x, z)):
				pond += 1
				pond_owned = pond_owned or CityDevelopment.owns(map, Vector2i(x, z))
	map.plot_tier = 1
	var pond_later: bool = false
	for z: int in range(-16, 16):
		for x: int in range(-16, 16):
			pond_later = pond_later or (terrain.is_water_cell(Vector2i(x, z)) and CityDevelopment.owns(map, Vector2i(x, z)))
	_check.call(pond > 2 and not pond_owned and pond_later, "the pond sits in an outer corner owned only after expanding")
	var hill: float = 0.0
	for x: int in range(-14, 14):
		hill = maxf(hill, terrain.height_at(float(x), -12.5))
	_check.call(hill > 1.5, "a hill rises near one edge of the land")
	terrain.free()


func _gestures() -> void:
	var gesture := MapGesture.new()
	gesture.press(0, Vector2(500, 400))
	gesture.press(1, Vector2(700, 400))
	_check.call(gesture.drag(0, Vector2(500, 395)).is_empty(), "two fingers wait for a clear motion before moving the camera")
	gesture.drag(1, Vector2(700, 392))
	gesture.drag(0, Vector2(500, 384))
	gesture.drag(1, Vector2(700, 380))
	var tilt: Dictionary = gesture.drag(0, Vector2(500, 372))
	_check.call(gesture.pair_mode == "tilt" and tilt.has("tilt") and not tilt.has("from"), "two side-by-side fingers sliding up tilt the camera")
	gesture.reset()
	gesture.press(0, Vector2(500, 400))
	gesture.press(1, Vector2(700, 400))
	var turn: Dictionary = gesture.drag(1, Vector2(700, 400) + Vector2(0, 60))
	_check.call(gesture.pair_mode == "free" and float(turn.get("twist", 0.0)) > 0.2 and turn.has("zoom"), "two fingers turning compute a twist with pan and pinch")
	gesture.reset()


func _sculpt_session(game: Node3D, tree: SceneTree) -> void:
	var b: Node3D = game.get_node("Builder")
	var view: Node3D = game.view
	var hud: CanvasLayer = game.hud
	var sculpt: CitySculpt = game.sculpt
	var terrain: CityTerrain = b.terrain
	view.set_process(false)
	_aim(view, Vector3(5, 0, 5), 40.0)
	var cash: int = b.map.cash
	game._action("terrain")
	_check.call(sculpt.active and b.mode == b.Mode.VIEW and view.sculpting and not view.plain_view and game.get_node("Ground").visible, "Địa hình enters sculpt mode with the edit grid, without leaving Builder view mode")
	_check.call(hud._sculpt_layer.visible and not hud._dock_panel.visible and not hud._mission_button.visible and not hud._land.visible, "sculpt panel replaces the dock, mission card and land button")
	_check.call(not sculpt.can_undo() and hud._sculpt_undo.disabled, "undo starts disabled with nothing to undo")
	var center: Vector2 = view.get_viewport().get_visible_rect().size / 2.0
	var before: PackedFloat32Array = terrain.heights.duplicate()
	view._press_pointer(0, center)
	for i: int in range(20):
		view._drag_pointer(0, center + Vector2(2.0 * i, 0.0))
		sculpt.step(STEP)
	view._release_pointer(0, center + Vector2(40, 0))
	var after_first: PackedFloat32Array = terrain.heights.duplicate()
	_check.call(after_first != before and sculpt.undo_count == 1 and not hud._sculpt_undo.disabled, "one finger stroke raises the land and makes one undo step")
	_check.call(b.map.cash == cash and b._dirty, "sculpting is free and marks the city for saving")
	_check.call(not b.has_selection, "a sculpt stroke never selects a cell")
	game._action("sculpt_tool_1")
	view._press_pointer(0, center)
	for i: int in range(15):
		sculpt.step(STEP)
	view._release_pointer(0, center)
	_check.call(sculpt.undo_count == 2 and terrain.heights != after_first, "a second stroke is a second undo step")
	game._action("sculpt_undo")
	_check.call(sculpt.undo_count == 1 and terrain.heights == after_first, "undo reverts exactly the last stroke")
	# Two fingers: never sculpt, always move the camera.
	var camera_before: Vector3 = view.camera_position
	var yaw_before: float = view.camera_rotation.y
	view._press_pointer(0, center - Vector2(120, 0))
	view._press_pointer(1, center + Vector2(120, 0))
	for i: int in range(10):
		view._drag_pointer(0, center - Vector2(120, 0) + Vector2(6.0 * i, 3.0 * i))
		view._drag_pointer(1, center + Vector2(120, 0) + Vector2(6.0 * i, 9.0 * i))
		sculpt.step(STEP)
	view._release_pointer(1, center)
	view._release_pointer(0, center)
	_check.call(terrain.heights == after_first and sculpt.undo_count == 1, "two-finger gestures never sculpt")
	_check.call(view.camera_position != camera_before and not is_equal_approx(view.camera_rotation.y, yaw_before), "two fingers pan and twist the camera while sculpting")
	# A second finger right after the first: the brief touch is reverted.
	view._press_pointer(0, center)
	for i: int in range(4):
		sculpt.step(STEP)
	view._input(_touch(0, center, true))
	view._input(_touch(1, center + Vector2(200, 0), true))
	view._press_pointer(1, center + Vector2(200, 0))
	_check.call(not sculpt.stroke_active and terrain.heights == after_first and sculpt.undo_count == 1, "a second finger landing right away reverts the brief touch")
	view.reset_gestures()
	# A second finger mid-stroke ends the stroke cleanly and keeps it.
	view._input(_touch(0, center, true))
	view._press_pointer(0, center)
	for i: int in range(15):
		sculpt.step(STEP)
	view._input(_touch(1, center + Vector2(200, 0), true))
	view._press_pointer(1, center + Vector2(200, 0))
	var kept: PackedFloat32Array = terrain.heights.duplicate()
	for i: int in range(5):
		view._drag_pointer(1, center + Vector2(200 + 8 * i, 0))
		sculpt.step(STEP)
	_check.call(not sculpt.stroke_active and sculpt.undo_count == 2 and terrain.heights == kept, "a second finger mid-stroke ends the stroke as one undo step and then only moves the camera")
	view.reset_gestures()
	view._touches_down.clear()
	# Flatten levels to the height under the finger at the start.
	game._action("sculpt_tool_2")
	var start_world: Vector3 = b.screen_ground(center)
	var target: float = terrain.height_at(start_world.x, start_world.z)
	view._press_pointer(0, center)
	for i: int in range(40):
		view._drag_pointer(0, center + Vector2(3.0 * i, 0.0))
		sculpt.step(STEP)
	view._release_pointer(0, center + Vector2(120, 0))
	_check.call(is_equal_approx(sculpt._target, target), "flatten keeps the height where the stroke started")
	# Mouse: right drag pans, left drag sculpts.
	var heights_now: PackedFloat32Array = terrain.heights.duplicate()
	camera_before = view.camera_position
	view._press_pointer(view.PAN_POINTER, center)
	for i: int in range(6):
		view._drag_pointer(view.PAN_POINTER, center + Vector2(20.0 * (i + 1), 0.0))
		sculpt.step(STEP)
	view._release_pointer(view.PAN_POINTER, center + Vector2(120, 0))
	_check.call(view.camera_position != camera_before and terrain.heights == heights_now, "right mouse drag pans without sculpting")
	# Water level: refused over built cells, one undo step otherwise.
	game._action("sculpt_tool_5")
	_check.call(not view.sculpting or not sculpt.is_brush_tool(), "water level tool takes no brush strokes")
	var level: float = terrain.water_level
	var built: Array[Vector2i] = game._built_cells()
	var refused: String = sculpt.set_water(0.4, built)
	_check.call(not refused.is_empty() and sculpt.flooded_cells(terrain.water_level, built).is_empty() and terrain.water_level < 0.0, "raising the water over built cells is refused and stops at the safe level")
	var undo_steps: int = sculpt.undo_count
	game._action("sculpt_water_down")
	_check.call(terrain.water_level < level + 0.5 and sculpt.undo_count == undo_steps + 1, "each water level change is one undo step")
	for i: int in range(30):
		game._action("sculpt_water_up")
	_check.call(sculpt.flooded_cells(terrain.water_level, built).is_empty() and terrain.water_level <= sculpt.safe_water_limit(built) + 0.001, "repeated + never floods a built cell")
	hud._water_slider.drag_started.emit()
	hud._water_slider.value = CityTerrain.MIN_WATER + 0.1
	_check.call(is_equal_approx(terrain.water_level, CityTerrain.MIN_WATER + 0.1), "the water slider previews the level live while dragging")
	var steps_dragging: int = sculpt.undo_count
	hud._water_slider.value = CityTerrain.MIN_WATER + 0.2
	hud._water_slider.drag_ended.emit(true)
	_check.call(sculpt.undo_count == steps_dragging + 1 and is_equal_approx(terrain.water_level, CityTerrain.MIN_WATER + 0.2), "one slider drag is one undo step")
	_check.call(b.map.cash == cash, "water level changes are free")
	game._action("sculpt_done")
	_check.call(not sculpt.active and not view.sculpting and view.plain_view and not game.get_node("Ground").visible and hud._dock_panel.visible, "Xong leaves sculpt mode and restores the dock")
	_check.call(is_zero_approx((terrain.land_material.get_shader_parameter("brush") as Vector3).z), "the brush ring hides when sculpting ends")
	game._action("terrain")
	_check.call(not sculpt.can_undo(), "undo history starts fresh in each sculpt session")
	game._open_menu()
	_check.call(not sculpt.active and not hud._sculpting, "opening the menu leaves sculpt mode")
	game._start()
	view.set_process(true)
	await tree.process_frame


func _hud(game: Node3D, tree: SceneTree) -> void:
	var hud: CanvasLayer = game.hud
	_check.call(hud._dock_buttons.has("terrain") and hud._dock_buttons["terrain"].text == "Địa hình", "the dock offers Địa hình")
	game._action("terrain")
	var window: Window = tree.root
	var previous: Vector2i = window.size
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(667, 375)]:
		window.size = size
		await tree.process_frame
		if hud._sculpt_tween != null:
			hud._sculpt_tween.kill()
		hud._set_sculpt_slide(0.0)
		for notch: bool in [false, true]:
			if notch:
				# Same insets as `--simulate-notch` (47 pt sides, 21 pt home indicator).
				var area: Vector2 = hud.get_viewport().get_visible_rect().size
				var points: float = area.y / 390.0
				hud._safe.position = Vector2(47.0 * points + 16.0, 10.0)
				hud._safe.size = area - Vector2(47.0 * points + 16.0, 21.0 * points + 10.0) - hud._safe.position
				await tree.process_frame
				hud._place_sculpt()
			var safe := Rect2(hud._safe.global_position, hud._safe.size)
			var buttons: Array[Button] = []
			buttons.append_array(hud._sculpt_tools)
			buttons.append_array(hud._sculpt_sizes)
			buttons.append_array(hud._sculpt_strengths)
			buttons.append(hud._sculpt_undo)
			var fits: bool = hud._sculpt_tools.size() == 6 and hud._sculpt_sizes.size() == 3 and hud._sculpt_strengths.size() == 2
			var touch: bool = true
			for button: Button in buttons:
				var rect: Rect2 = button.get_global_rect()
				fits = fits and safe.grow(0.5).encloses(rect)
				touch = touch and rect.size.x >= HUDTheme.TOUCH and rect.size.y >= HUDTheme.TOUCH
			var bar: Rect2 = hud._sculpt_bar.get_global_rect()
			var card: Rect2 = hud._sculpt_card.get_global_rect()
			fits = fits and safe.grow(0.5).encloses(bar) and safe.grow(0.5).encloses(card) and not bar.intersects(card)
			_check.call(fits, "sculpt tools fit the screen %s%s" % [size, " with notch" if notch else ""])
			_check.call(touch, "sculpt buttons keep 84 px touch targets %s%s" % [size, " with notch" if notch else ""])
		hud._layout_safe_area()
	game._action("sculpt_tool_5")
	await tree.process_frame
	var slider: Rect2 = hud._water_slider.get_global_rect()
	_check.call(slider.size.x >= HUDTheme.TOUCH and slider.size.y > 150.0 and Rect2(hud._safe.global_position, hud._safe.size).encloses(hud._sculpt_card.get_global_rect()), "the water slider is tall, thumb-wide and on screen")
	game._action("sculpt_tool_0")
	_check.call(hud._sculpt_tools[0].theme_type_variation == "DockActive" and hud._sculpt_tools[1].theme_type_variation == "DockButton", "the chosen tool shows an active state")
	game._action("sculpt_done")
	window.size = previous
	await tree.process_frame


func _camera(game: Node3D) -> void:
	var b: Node3D = game.get_node("Builder")
	var view: Node3D = game.view
	view.set_process(false)
	# Earlier checks may leave reduced motion on (a static); pans here assume full motion.
	var was_reduced: bool = CityFeedback.motion_reduced
	CityFeedback.motion_reduced = false
	var terrain: CityTerrain = b.terrain
	# Pan over the generated hill: the ground under the finger stays under the finger.
	_aim(view, Vector3(-2, 0, -12), 34.0)
	var start: Vector2 = view.get_viewport().get_visible_rect().size / 2.0
	var grabbed: Variant = b.screen_ground(start)
	view._press_pointer(0, start)
	var finish: Vector2 = start + Vector2(90, 50)
	view._drag_pointer(0, start + Vector2(30, 10))
	view._drag_pointer(0, finish)
	view._release_pointer(0, finish)
	_check.call(grabbed is Vector3 and (grabbed as Vector3).y > 0.8 and view.camera.unproject_position(grabbed).distance_to(finish) < 3.0, "panning on a hill keeps the grabbed ground under the finger")
	CityFeedback.motion_reduced = was_reduced
	var peak := Vector3(-2, 0, -12.5)
	for x: int in range(-8, 5):
		if terrain.height_at(float(x), -12.5) > terrain.height_at(peak.x, peak.z):
			peak.x = float(x)
	view.reset_gestures()
	_aim(view, peak, 34.0)
	for i: int in range(60):
		view._process(STEP)
	_check.call(view._lift > 1.0 and absf(view.position.y - terrain.height_at(peak.x, peak.z)) < 0.1, "the orbit point rides up onto the hill")
	view.reset_gestures()
	view.camera_rotation.x = -35.0
	view._apply_gesture({"tilt": -400.0})
	_check.call(is_equal_approx(view.camera_rotation.x, view.MAX_PITCH), "tilt stops at the shallow limit")
	view._apply_gesture({"tilt": 2000.0})
	_check.call(is_equal_approx(view.camera_rotation.x, view.MIN_PITCH), "tilt stops at the top-down limit")
	view.camera_rotation.x = -45.0
	view.rotation_degrees = view.camera_rotation
	# Twist: fingers turning clockwise turn the map with them.
	var middle: Vector2 = start
	var left: Vector2 = middle - Vector2(150, 0)
	var right: Vector2 = middle + Vector2(150, 0)
	var under_right: Variant = b.screen_ground(right)
	var turned_left: Vector2 = middle - Vector2(150, 0).rotated(0.25)
	var turned_right: Vector2 = middle + Vector2(150, 0).rotated(0.25)
	view._apply_gesture({"pair": true, "zoom": 1.0, "from": middle, "to": middle, "twist": 0.25})
	var follow: float = view.camera.unproject_position(under_right).distance_to(turned_right)
	var against: float = view.camera.unproject_position(under_right).distance_to(middle + Vector2(150, 0).rotated(-0.25))
	_check.call(follow < against * 0.6, "a two-finger twist turns the map with the fingers")
	var yaw: float = view.camera_rotation.y
	view.rotate_camera()
	_check.call(is_equal_approx(view.camera_rotation.y, yaw + 90.0) and turned_left != left, "the rotate button still turns the view a quarter")
	view.camera_rotation = Vector3(-35, 45, 0)
	view.rotation_degrees = view.camera_rotation
	view.set_process(true)


func _campaign(game: Node3D) -> void:
	var b: Node3D = game.get_node("Builder")
	var sculpt: CitySculpt = game.sculpt
	var terrain: CityTerrain = b.terrain
	var cash: int = b.map.cash
	game._action("terrain")
	var outside: Vector2 = Vector2(12.0, -12.0)
	var before: float = terrain.height_at(outside.x, outside.y)
	sculpt.begin_stroke(terrain.surface(outside.x, outside.y))
	for i: int in range(20):
		sculpt.step(STEP)
	sculpt.end_stroke()
	var inside_before: float = terrain.height_at(4.0, 4.0)
	sculpt.begin_stroke(terrain.surface(4.0, 4.0))
	for i: int in range(20):
		sculpt.step(STEP)
	sculpt.end_stroke()
	_check.call(is_equal_approx(before, terrain.height_at(outside.x, outside.y)) and terrain.height_at(4.0, 4.0) > inside_before + 0.3, "campaign sculpting only moves owned land")
	_check.call(b.map.cash == cash, "campaign sculpting never costs money")
	game._action("sculpt_done")


func _aim(view: Node3D, center: Vector3, zoom: float) -> void:
	view.stop_motion()
	view.camera_position = center
	view.camera_rotation = Vector3(-35, 45, 0)
	view.set_zoom(zoom)
	view.position = center
	view.rotation_degrees = view.camera_rotation
	view.camera.position = Vector3(0, 0, zoom)
	view._lift = 0.0


func _touch(index: int, at: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	return event
