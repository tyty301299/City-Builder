class_name PremiumUIChecks
extends RefCounted
## Premium features and HUD polish: the tree and garden brush (painting, erasing, undo,
## building clears, re-seating on sculpted land, the v6 save and old saves), stats
## sampling, photo mode, settings that persist, grouped toasts and panels that fit.

var _check: Callable


func run(runner: Node) -> void:
	_check = runner.check
	var tree: SceneTree = runner.get_tree()
	var game: Node3D = preload("res://scenes/main.tscn").instantiate()
	var b: Node3D = game.get_node("Builder")
	b.save_path = ProjectSettings.globalize_path("res://build/test-data/premium-%d/city-v1.json" % Time.get_ticks_usec())
	runner.add_child(game)
	await tree.process_frame
	game._action("create_sandbox")
	await tree.process_frame
	if game._story_open:
		game._action("story_continue")
	b.simulation_enabled = false
	await _painting(game, tree)
	await _saving(game, tree)
	_stats(game)
	await _photo(game, tree)
	_settings(game)
	_toasts(game)
	await _fit(game, tree)
	b._dirty = false
	b._save_debounce.stop()
	game.queue_free()
	await tree.process_frame


## A free, dry, gentle spot at least `room` away from anything built.
func _free_spot(game: Node3D, near: Vector2) -> Vector2:
	var decor: CityDecorations = game.decor
	for radius: int in range(0, 14):
		for step: int in range(0, 16):
			var angle: float = TAU * step / 16.0
			var spot: Vector2 = near + Vector2(cos(angle), sin(angle)) * radius
			var clear: bool = true
			for dx: int in range(-2, 3):
				for dz: int in range(-2, 3):
					clear = clear and decor.can_grow(spot + Vector2(dx, dz) * 0.5)
			if clear:
				return spot
	return near


func _painting(game: Node3D, tree: SceneTree) -> void:
	var b: Node3D = game.get_node("Builder")
	var hud: CanvasLayer = game.hud
	var decor: CityDecorations = game.decor
	_check.call(hud._dock_buttons.has("decor") and hud._dock_buttons["decor"].text == "Cây cối", "the dock offers Cây cối for trees and gardens")
	game._action("decor")
	_check.call(decor.active and hud._decor_layer.visible and not hud._dock_panel.visible and game.view.sculpting and not game.view.plain_view, "the tree brush replaces the dock and turns one finger into a brush")
	_check.call(not b.life._markers.visible, "warning bubbles step aside while painting trees")
	var center: Vector2 = game.get_viewport().get_visible_rect().size / 2.0
	game.view.sculpt_started.emit(center)
	var routed: bool = decor.stroke_active and not game.sculpt.stroke_active
	game.view.sculpt_ended.emit(false)
	_check.call(routed and not decor.stroke_active, "one-finger strokes go to the tree brush, not the land")
	var cash: int = b.map.cash
	var spot: Vector2 = _free_spot(game, Vector2(-7, -7))
	game._action("decor_brush_%d" % CityDecorations.Brush.FOREST)
	game._action("decor_size_2")
	decor.begin_stroke(b.terrain.surface(spot.x, spot.y))
	for i: int in range(24):
		decor.move_stroke(b.terrain.surface(spot.x + i * 0.08, spot.y))
		decor.step(CityDecorations.TICK)
	game._on_sculpt_ended(false)
	var painted: int = decor.count()
	var trees: int = decor.count_kind(CityDecorations.Kind.PINE) + decor.count_kind(CityDecorations.Kind.OAK) + decor.count_kind(CityDecorations.Kind.EUCALYPTUS)
	_check.call(painted > 10 and trees == painted, "a forest stroke plants a mix of trees")
	_check.call(decor.count_kind(CityDecorations.Kind.PINE) > 0 and decor.count_kind(CityDecorations.Kind.OAK) > 0, "the forest mixes pines and round oaks")
	_check.call(b.map.cash == cash and b.map.decorations.size() == painted * CityDecorations.RECORD and b._dirty, "painting is free and marks the city for saving")
	var seated: bool = true
	var dry: bool = true
	for kind: int in range(CityDecorations.KIND_COUNT):
		var points: PackedVector2Array = decor.points(kind)
		for slot: int in range(points.size()):
			var at: Vector2 = points[slot]
			var transform: Transform3D = decor.instance_transform(kind, slot)
			seated = seated and absf(transform.origin.y - (b.terrain.height_at(at.x, at.y) + CityTerrain.BASE - 0.03)) < 0.001
			dry = dry and not b.terrain.is_underwater(at.x, at.y) and b.gridmap.get_cell_item(Vector3i(roundi(at.x), 0, roundi(at.y))) == -1
	_check.call(seated, "every tree stands on the land surface")
	_check.call(dry, "no tree grows on water or a built cell")
	_check.call(decor.drawn(CityDecorations.Kind.PINE) == decor.count_kind(CityDecorations.Kind.PINE), "each kind draws as one MultiMesh")
	# Never on roads, water or outside the owned plot.
	_check.call(not decor.add(CityDecorations.Kind.OAK, Vector2(0, 0)), "trees never grow on the entrance road")
	_check.call(not decor.add(CityDecorations.Kind.OAK, Vector2(30, 30)), "trees never grow outside the land")
	var wet := Vector2.INF
	for x: int in range(-15, 16):
		for z: int in range(-15, 16):
			if b.terrain.is_underwater(x, z) and wet == Vector2.INF:
				wet = Vector2(x, z)
	_check.call(wet != Vector2.INF and not decor.add(CityDecorations.Kind.PINE, wet), "trees never grow in the pond")
	# Undo per stroke.
	var before: int = decor.count()
	var other: Vector2 = _free_spot(game, Vector2(7, -8))
	game._action("decor_brush_%d" % CityDecorations.Brush.FLOWERS)
	decor.begin_stroke(b.terrain.surface(other.x, other.y))
	for i: int in range(10):
		decor.step(CityDecorations.TICK)
	game._on_sculpt_ended(false)
	_check.call(decor.count_kind(CityDecorations.Kind.FLOWERS) > 0 and decor.undo_count == 2, "a flower stroke adds beds and one undo step")
	game._action("decor_undo")
	_check.call(decor.count() == before and decor.count_kind(CityDecorations.Kind.FLOWERS) == 0 and b.map.decorations.size() == before * CityDecorations.RECORD, "undo removes exactly the last stroke")
	decor.begin_stroke(b.terrain.surface(other.x, other.y))
	for i: int in range(4):
		decor.step(CityDecorations.TICK)
	game._on_sculpt_ended(true)
	_check.call(decor.count() == before, "a second finger right away reverts the stroke")
	# Hedges follow the finger in a row.
	game._action("decor_brush_%d" % CityDecorations.Brush.HEDGE)
	var row: Vector2 = _free_spot(game, Vector2(-8, 8))
	var made: int = decor.dab(row + Vector2(1.5, 0), row - Vector2(1.5, 0))
	_check.call(made >= 6, "a hedge stroke lays a continuous row")
	# Eraser.
	game._action("decor_brush_%d" % CityDecorations.Brush.ERASE)
	game._action("decor_size_2")
	var erased: int = decor.erase_at(spot + Vector2(1.0, 0), 3.0)
	_check.call(erased > 0 and decor.count() == before + made - erased, "the eraser removes decorations under the brush")
	# Re-seat on sculpted land: debounced, never per brush frame.
	var kind: int = CityDecorations.Kind.HEDGE
	var at: Vector2 = decor.points(kind)[0]
	var old_y: float = decor.instance_transform(kind, 0).origin.y
	var unpinned: Array[Vector2i] = []
	b.terrain.set_pins(unpinned, 16.0)
	b.terrain.apply_brush(CityTerrain.Tool.RAISE, at, 1.5, 3.0, 0.3)
	_check.call(is_equal_approx(decor.instance_transform(kind, 0).origin.y, old_y) and not decor._reseat_timer.is_stopped(), "trees wait for the land to rest before re-seating")
	decor.settle()
	var raised: Transform3D = decor.instance_transform(kind, 0)
	_check.call(raised.origin.y > old_y + 0.2 and absf(raised.origin.y - (b.terrain.height_at(at.x, at.y) + CityTerrain.BASE - 0.03)) < 0.001, "trees follow the land when it is sculpted under them")
	b.sync_terrain_pins(true)
	# Lean with the slope, a little.
	var placed: bool = false
	for step: int in range(32):
		var slope_point: Vector2 = at + Vector2.from_angle(step * 0.7) * (0.5 + 0.05 * step)
		var normal: Vector3 = b.terrain.normal_at(slope_point.x, slope_point.y)
		if normal.y > 0.97 or not decor.add(CityDecorations.Kind.OAK, slope_point):
			continue
		var slot: int = decor.count_kind(CityDecorations.Kind.OAK) - 1
		var up: Vector3 = decor.instance_transform(CityDecorations.Kind.OAK, slot).basis.y.normalized()
		var share: float = up.angle_to(Vector3.UP) / normal.angle_to(Vector3.UP)
		_check.call(absf(share - CityDecorations.LEAN[CityDecorations.Kind.OAK]) < 0.03 and up.cross(Vector3.UP).dot(normal.cross(Vector3.UP)) > 0.0, "trees lean slightly with the slope")
		placed = true
		break
	if not placed:
		_check.call(false, "trees lean slightly with the slope (no sloped spot)")
	# Building on a cell clears it.
	var cell := Vector2i(roundi(at.x), roundi(at.y))
	game._action("decor_done")
	var occupied_before: int = 0
	for k: int in range(CityDecorations.KIND_COUNT):
		for p: Vector2 in decor.points(k):
			if Vector2i(roundi(p.x), roundi(p.y)) == cell:
				occupied_before += 1
	b.terrain.flatten_cell(cell, b.terrain.cell_height(cell))
	b.select_structure(12)
	b.selected_cell = Vector3i(cell.x, 0, cell.y)
	b.has_selection = true
	b.confirm_selection()
	b.cancel_selection()
	var left: int = 0
	for k: int in range(CityDecorations.KIND_COUNT):
		for p: Vector2 in decor.points(k):
			if Vector2i(roundi(p.x), roundi(p.y)) == cell:
				left += 1
	_check.call(occupied_before > 0 and b.gridmap.get_cell_item(Vector3i(cell.x, 0, cell.y)) == 12 and left == 0, "building on a cell clears the decorations there")
	_check.call(b.map.decorations.size() == decor.count() * CityDecorations.RECORD, "the saved decorations follow the clearing")
	# The cap holds and stays cheap.
	var start: int = Time.get_ticks_msec()
	var bytes := PackedByteArray()
	for i: int in range(CityDecorations.CAP + 200):
		var record := PackedByteArray()
		record.resize(CityDecorations.RECORD)
		record.encode_u16(0, CityDecorations.quantize(-14.0 + (i % 60) * 0.47 - CityTerrain.ORIGIN.x))
		record.encode_u16(2, CityDecorations.quantize(-14.0 + (i / 60) * 0.4 - CityTerrain.ORIGIN.y))
		record[4] = i % CityDecorations.KIND_COUNT
		record[5] = i % 256
		bytes.append_array(record)
	var keep: PackedByteArray = decor.export_bytes()
	decor.import_bytes(bytes)
	var elapsed: int = Time.get_ticks_msec() - start
	_check.call(decor.count() == CityDecorations.CAP, "no more than %d decorations are kept" % CityDecorations.CAP)
	_check.call(decor.get_child_count() == CityDecorations.KIND_COUNT + 1 and elapsed < 4000, "4000 decorations load in a few draw calls (%d ms)" % elapsed)
	decor.import_bytes(keep)
	await tree.process_frame


func _saving(game: Node3D, tree: SceneTree) -> void:
	var b: Node3D = game.get_node("Builder")
	var decor: CityDecorations = game.decor
	var count: int = decor.count()
	var first: Vector2 = decor.points(CityDecorations.Kind.PINE)[0] if decor.count_kind(CityDecorations.Kind.PINE) > 0 else Vector2.ZERO
	_check.call(count > 0 and b.save_city(true) == OK, "a city with painted trees saves")
	var document: Dictionary = SaveStore.encode(b.snapshot(), b.structures)
	_check.call(int(document.schema_version) == 6 and document.decorations is Dictionary and str(document.decorations.data).length() < count * 12, "decorations save in the compact v6 form")
	decor.clear()
	b.map.decorations = PackedByteArray()
	_check.call(b.load_city() and decor.count() == count, "painted trees come back on reload")
	var found: bool = false
	for p: Vector2 in decor.points(CityDecorations.Kind.PINE):
		found = found or p.distance_to(first) < 0.002
	_check.call(found, "tree positions survive the save within a millimetre")
	# Strict validation: any bad decoration rejects the whole save.
	var bad: Dictionary = document.duplicate(true)
	bad.decorations = {"count": count + 1, "data": document.decorations.data}
	_check.call(SaveStore.decode(bad, b.structures) == null, "a decoration count that does not match its data is rejected")
	bad.decorations = {"count": 2, "data": "@@@@"}
	_check.call(SaveStore.decode(bad, b.structures) == null, "corrupt decoration data is rejected")
	bad.decorations = "trees"
	_check.call(SaveStore.decode(bad, b.structures) == null, "decorations of the wrong type are rejected")
	var record := PackedByteArray()
	record.resize(CityDecorations.RECORD)
	record.encode_u16(0, CityDecorations.quantize(0.0 - CityTerrain.ORIGIN.x))
	record.encode_u16(2, CityDecorations.quantize(0.0 - CityTerrain.ORIGIN.y))
	record[4] = CityDecorations.Kind.OAK
	bad.decorations = CityDecorations.encode(record)
	_check.call(SaveStore.decode(bad, b.structures) == null, "a tree saved on a built cell is rejected")
	record[4] = 9
	record.encode_u16(0, CityDecorations.quantize(-12.0 - CityTerrain.ORIGIN.x))
	bad.decorations = CityDecorations.encode(record)
	_check.call(SaveStore.decode(bad, b.structures) == null, "an unknown decoration kind is rejected")
	var campaign := DataMap.new()
	campaign.plot_tier = 0
	record[4] = CityDecorations.Kind.OAK
	record.encode_u16(0, CityDecorations.quantize(14.0 - CityTerrain.ORIGIN.x))
	campaign.decorations = record
	var locked: Dictionary = SaveStore.encode(campaign, b.structures)
	_check.call(int(locked.decorations.count) == 0, "decorations outside the owned plot are never written")
	locked.decorations = CityDecorations.encode(record)
	_check.call(SaveStore.decode(locked, b.structures) == null, "a tree outside the owned plot is rejected")
	bad = document.duplicate(true)
	bad.history = [1, 2]
	_check.call(SaveStore.decode(bad, b.structures) == null, "stats history must hold whole samples")
	bad.history = [1, 2, 101]
	_check.call(SaveStore.decode(bad, b.structures) == null, "stats history values stay in range")
	bad.erase("decorations")
	bad.history = []
	_check.call(SaveStore.decode(bad, b.structures) == null, "a v6 save must declare its decorations")
	# v5 and older load with no decorations and no history.
	var old: Dictionary = document.duplicate(true)
	old.erase("decorations")
	old.erase("history")
	old.schema_version = 5
	var restored: DataMap = SaveStore.decode(old, b.structures)
	_check.call(restored != null and restored.decorations.is_empty() and restored.history.is_empty() and restored.structures.size() == b.snapshot().structures.size(), "v5 saves load with no decorations")
	old.schema_version = 4
	old.erase("terrain")
	old.erase("water_level")
	_check.call(SaveStore.decode(old, b.structures) != null, "v4 saves still load")
	await tree.process_frame


func _stats(game: Node3D) -> void:
	var b: Node3D = game.get_node("Builder")
	var hud: CanvasLayer = game.hud
	var map := DataMap.new()
	var economy := CityEconomy.new()
	for i: int in range(CityStats.LIMIT + 15):
		map.population = i
		map.cash = 3000000000 if i == 3 else i * 10
		CityStats.record(map, economy)
	var series: PackedFloat32Array = CityStats.series(map, CityStats.POPULATION)
	_check.call(CityStats.samples(map) == CityStats.LIMIT and series[0] == 15.0 and series[series.size() - 1] == CityStats.LIMIT + 14, "stats keep the latest samples in a bounded ring")
	var cash: PackedFloat32Array = CityStats.series(map, CityStats.CASH)
	var bounded: bool = true
	for value: float in cash:
		bounded = bounded and value >= 0.0 and value <= CityStats.MAXIMA[CityStats.CASH]
	_check.call(bounded and CityStats.needs(map, economy).size() == 5, "stats values stay in range and the needs list is complete")
	# One sample per budget cycle while the city runs.
	var samples: int = CityStats.samples(b.map)
	b.simulation_enabled = true
	for i: int in range(20):
		b._process(1.0)
	b.simulation_enabled = false
	_check.call(CityStats.samples(b.map) == samples + 2, "the city records one stats sample per 10-second cycle")
	game._action("stats")
	_check.call(hud.stats_visible() and not hud._dock_panel.visible and hud._stats_charts[0].values.size() == CityStats.samples(b.map), "Thống kê opens charts of the city's history")
	game._action("stats_close")
	_check.call(not hud.stats_visible() and hud._dock_panel.visible, "closing stats returns the dock")


func _photo(game: Node3D, tree: SceneTree) -> void:
	var b: Node3D = game.get_node("Builder")
	var hud: CanvasLayer = game.hud
	var view: Node3D = game.view
	# A stand-in sky with the CityDaylight API, as the world branch will provide.
	var sky_script := GDScript.new()
	sky_script.source_code = "extends Node\nvar hour: float = 10.0\nvar auto_cycle: bool = true\nvar weather: String = \"clear\"\nfunc set_hour(h: float) -> void:\n\thour = h\nfunc set_weather(kind: String) -> void:\n\tweather = kind\nfunc night_amount() -> float:\n\treturn 0.0\n"
	sky_script.reload()
	# The real sky (CityDaylight) when the game has one; otherwise the stand-in.
	var sky: Node = game.get_node_or_null("Daylight")
	var stand_in: bool = sky == null
	if stand_in:
		sky = Node.new()
		sky.set_script(sky_script)
		sky.name = "Daylight"
		game.add_child(sky)
	var before_sky: Dictionary = {"hour": float(sky.get("hour")), "weather": str(sky.get("weather")), "auto": bool(sky.get("auto_cycle"))}
	var camera: Dictionary = {"position": view.camera_position, "rotation": view.camera_rotation, "zoom": view.zoom}
	game._action("photo")
	_check.call(hud.is_photo() and hud._photo_layer.visible and not hud._dock_panel.visible and not hud._mission_button.visible, "photo mode hides the HUD and shows its own controls")
	_check.call(not b.input_enabled and view.input_enabled and not b.life._markers.visible and not game.get_node("CityEntrance").visible, "photo mode keeps the camera but never selects, and hides labels")
	_check.call(hud._photo_sky.visible and not bool(sky.get("auto_cycle")), "photo mode offers time of day and pauses the sky's own clock")
	hud._photo_hour.value = 18.5
	game._action("photo_weather_rain")
	_check.call(is_equal_approx(float(sky.get("hour")), 18.5) and str(sky.get("weather")) == "rain", "the time slider and weather chips drive the sky")
	view.tilt_camera(-40.0)
	view.set_zoom(5.0)
	_check.call(view.camera_rotation.x > view.MAX_PITCH and view.zoom < view.MIN_ZOOM, "the photo camera can go lower and closer than play")
	game._on_world_tapped(Vector2(640, 360))
	_check.call(not b.has_selection, "a tap in photo mode never selects a building")
	await tree.create_timer(0.6).timeout
	_check.call(not hud._safe.visible, "the HUD fades out completely for photos")
	game._action("photo_capture")
	for i: int in range(4):
		await tree.process_frame
	_check.call(hud.is_photo() and hud._photo_layer.visible, "capturing keeps photo mode with its controls back")
	game._action("photo_exit")
	_check.call(not hud.is_photo() and hud._safe.visible and hud._dock_panel.visible and b.input_enabled and b.life._markers.visible, "leaving photo mode restores the HUD and input")
	_check.call(view.camera_rotation == camera.rotation and view.camera_position == camera.position and is_equal_approx(view.zoom, camera.zoom), "leaving photo mode restores the camera")
	_check.call(absf(float(sky.get("hour")) - float(before_sky.hour)) < 0.01 and str(sky.get("weather")) == str(before_sky.weather) and bool(sky.get("auto_cycle")) == bool(before_sky.auto), "leaving photo mode restores the sky")
	await tree.create_timer(0.5).timeout
	_check.call(is_equal_approx(hud._safe.modulate.a, 1.0), "the HUD fades fully back in")
	if stand_in:
		game.remove_child(sky)
		sky.free()


func _settings(game: Node3D) -> void:
	var hud: CanvasLayer = game.hud
	var b: Node3D = game.get_node("Builder")
	game._action("settings")
	_check.call(hud.settings_visible() and hud._settings_card.get_global_rect().size.x > 0.0, "Cài đặt opens over the game")
	game._action("quality_1")
	game._on_volume("effects", 0.4, true)
	game._on_volume("ambience", 0.25, true)
	hud._auto_cycle_toggle.button_pressed = false
	game._action("toggle_auto_cycle")
	_check.call(not game.get_node("Sun").shadow_enabled and not game.decor.shadows and is_equal_approx(Audio.effects_volume, 0.4), "Tiết kiệm pin turns shadows off and volumes apply at once")
	var preferences := ConfigFile.new()
	_check.call(preferences.load(game._preferences_path()) == OK, "settings write the preferences file")
	var copy: Dictionary = {}
	var original: Dictionary = game.settings.duplicate()
	game._load_settings(preferences)
	copy = game.settings.duplicate()
	_check.call(int(copy.quality) == 1 and is_equal_approx(float(copy.effects), 0.4) and is_equal_approx(float(copy.ambience), 0.25) and not bool(copy.auto_cycle), "settings persist across launches")
	_check.call(original == copy, "the stored settings match what the player chose")
	preferences.set_value("graphics", "quality", "ultra")
	preferences.set_value("audio", "effects_volume", "loud")
	game._load_settings(preferences)
	_check.call(int(game.settings.quality) == 0 and is_equal_approx(float(game.settings.effects), 1.0), "unknown settings fall back to safe defaults")
	game._action("quality_0")
	game._on_volume("effects", 1.0, true)
	game._on_volume("ambience", 1.0, true)
	hud._auto_cycle_toggle.button_pressed = true
	game._action("toggle_auto_cycle")
	_check.call(game.get_node("Sun").shadow_enabled and game.decor.shadows, "Đẹp brings shadows back")
	game._action("settings_close")
	_check.call(not hud.settings_visible() and b.input_enabled, "closing settings returns to the city")


func _toasts(game: Node3D) -> void:
	var hud: CanvasLayer = game.hud
	hud._toast.hide()
	hud.show_notice("Đã xây công trình")
	hud.show_notice("Đã xây công trình")
	_check.call(hud._toast_label.text.ends_with("×2") and hud._toast_queue.is_empty(), "a repeated notice groups into one toast with a count")
	hud.show_notice("Hoàn thành mục tiêu")
	hud.show_notice("Đã lưu thành phố.")
	_check.call(hud._toast_queue.size() == 2 and hud._toast_label.text.begins_with("Đã xây"), "other notices wait their turn instead of stacking")
	hud._next_toast()
	_check.call(hud._toast.visible and hud._toast_label.text == "Hoàn thành mục tiêu" and hud._toast_queue.size() == 1, "the next notice shows when the current one leaves")
	hud._toast.hide()
	_check.call(hud._toast_queue.is_empty(), "hiding the toast drops waiting notices")


func _fit(game: Node3D, tree: SceneTree) -> void:
	var hud: CanvasLayer = game.hud
	var window: Window = tree.root
	var previous: Vector2i = window.size
	hud._motion_toggle.set_pressed_no_signal(true)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(667, 375)]:
		window.size = size
		hud.simulate_notch = true
		await tree.process_frame
		hud._layout_safe_area()
		await tree.process_frame
		var safe := Rect2(hud._safe.global_position, hud._safe.size).grow(0.5)
		var camera: Rect2 = hud._safe.get_node("CameraControls").get_global_rect()
		var states: Dictionary = {}
		states["dock"] = [hud._dock_panel]
		game._action("decor")
		hud._set_decor_slide(0.0)
		states["decor"] = [hud._decor_bar, hud._decor_card]
		var decor_fit: bool = not hud._decor_bar.get_global_rect().intersects(hud._decor_card.get_global_rect())
		_check.call(decor_fit and _fits(states["decor"], safe), "tree brush panels fit with the notch %s" % size)
		game._action("decor_done")
		game._action("stats")
		await tree.process_frame
		var stats: Rect2 = hud._stats_panel.get_global_rect()
		_check.call(_fits([hud._stats_panel], safe) and not stats.intersects(camera), "stats fit beside the camera buttons with the notch %s" % size)
		game._action("stats_close")
		await tree.process_frame
		_check.call(_fits([hud._dock_panel], safe) and hud._dock_panel.get_global_rect().size.x <= safe.size.x, "the dock with its new modes fits with the notch %s" % size)
		game._action("photo")
		await tree.process_frame
		_check.call(_fits([hud._photo_bar], safe), "photo controls fit with the notch %s" % size)
		game._action("photo_exit")
		game._action("settings")
		await tree.process_frame
		_check.call(_fits([hud._settings_card], Rect2(hud.get_viewport().get_visible_rect())), "settings fit the screen %s" % size)
		game._action("settings_close")
	window.size = previous
	hud.simulate_notch = false
	hud._motion_toggle.set_pressed_no_signal(false)
	await tree.process_frame
	hud._layout_safe_area()


## Every visible button inside the panels sits in `area` and is at least 84 × 84.
func _fits(panels: Array, area: Rect2) -> bool:
	var ok: bool = true
	for panel: Control in panels:
		ok = ok and panel.is_visible_in_tree() and area.encloses(panel.get_global_rect())
		for button: Button in panel.find_children("*", "Button", true, false):
			if not button.is_visible_in_tree():
				continue
			var rect: Rect2 = button.get_global_rect()
			ok = ok and area.encloses(rect) and rect.size.x >= HUDTheme.TOUCH - 0.5 and rect.size.y >= HUDTheme.TOUCH - 0.5
	return ok
