extends Node3D

signal changed
signal selection_changed
signal notice(message: String)
signal slot_action_requested(action: String)
signal placement_committed(cell: Vector2i, item: int)
signal checkpoint_finished(error: int, dispatch_us: int, total_us: int)

enum Mode { VIEW, BUILD, DEMOLISH, ROAD, MOVE, UPGRADE, EXPAND }

@export var structures: Array[Structure] = []
@export var selector: Node3D
@export var selector_container: Node3D
@export var view_camera: Camera3D
@export var gridmap: GridMap

var map := DataMap.new()
var index: int = 0
var mode: Mode = Mode.VIEW
var selected_cell := Vector3i.ZERO
var has_selection: bool = false
var save_path: String = "user://city-v1.json"
var active_slot: String = "campaign"
var input_enabled: bool = true
var simulation_enabled: bool = false
var economy := CityEconomy.new()
var _offline_sources: Dictionary = {}
var _dirty: bool = false
var _elapsed: float = 0.0
var _save_debounce: Timer
var _writer: Thread
var _write_started: int
var _dispatch_us: int
var _save_cells: Array[DataStructure] = []
var feedback: CityFeedback
var life: CityLife
var terrain: CityTerrain
## Draws the GridMap's cells standing on the sculpted land (the GridMap itself is hidden).
var structures_view: CityStructuresView
var _pin_key: int = 0
var road_cells: Array[Vector2i] = []
var road_anchor := Vector2i.ZERO
var road_horizontal_first: bool = true
var _road_end := Vector2i.ZERO
var _road_started: bool = false
var _road_ghosts: Array[MeshInstance3D] = []
var _road_ghost_key: String = ""
var _road_material := StandardMaterial3D.new()
var _move_source := Vector3i.ZERO
var _move_item: int = -1
var _move_orientation: int = 0
var _move_preview: bool = false
var _move_material := StandardMaterial3D.new()
var _upgrade_cell := Vector3i.ZERO
var _upgrade_source: int = -1
var _upgrade_target: int = -1
var _upgrade_orientation: int = 0
var _expansion_tier: int = -1


func _ready() -> void:
	_road_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_road_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_move_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_move_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var library := MeshLibrary.new()
	for item: int in range(structures.size()):
		library.create_item(item)
		library.set_item_mesh(item, _get_mesh(structures[item].model))
	gridmap.mesh_library = library
	terrain = CityTerrain.new()
	add_child(terrain)
	# The GridMap stays the data model at y = 0; this view draws it on the land.
	var road_items: Array[int] = []
	for item: int in range(structures.size()):
		if structures[item].kind == CityEconomy.ROAD:
			road_items.append(item)
	structures_view = CityStructuresView.new()
	add_child(structures_view)
	structures_view.configure(gridmap, terrain, library, road_items)
	gridmap.visible = false
	_update_preview()
	var timer := Timer.new()
	timer.wait_time = 20.0
	timer.timeout.connect(_periodic_save)
	add_child(timer)
	timer.start()
	_save_debounce = Timer.new()
	_save_debounce.one_shot = true
	_save_debounce.wait_time = 2.0
	_save_debounce.timeout.connect(_autosave)
	add_child(_save_debounce)
	feedback = CityFeedback.new()
	add_child(feedback)
	life = CityLife.new()
	add_child(life)
	life.configure(structures, library)
	changed.connect(sync_terrain_pins)
	_rebuild_economy()


func _process(delta: float) -> void:
	if _writer != null and not _writer.is_alive():
		_finish_write()
	if not simulation_enabled:
		return
	_elapsed += minf(delta, 1.0)
	while _elapsed >= 1.0:
		_elapsed -= 1.0
		var previous_population: int = map.population
		var settled: bool = economy.step(map)
		life.update_population(map.population)
		_advance_progress(settled)
		if previous_population == 0 and map.population > 0:
			feedback.arrivals(economy.connected_home_cells)
			Audio.cue("arrivals")
		_dirty = true
		_update_selector()
		changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event.is_action_pressed("rotate"):
		rotate_selection()
	elif event.is_action_pressed("demolish"):
		set_mode(Mode.DEMOLISH)
	elif event.is_action_pressed("save"):
		save_city()
	elif event.is_action_pressed("load"):
		slot_action_requested.emit("load")
	elif event.is_action_pressed("load_resources"):
		slot_action_requested.emit("sample")
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			confirm_selection()
		elif event.keycode == KEY_ESCAPE:
			cancel_selection()
func _input(event: InputEvent) -> void:
	if not input_enabled or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed("structure_next"):
		select_structure(wrapi(index + 1, 0, structures.size()))
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("structure_previous"):
		select_structure(wrapi(index - 1, 0, structures.size()))
		get_viewport().set_input_as_handled()
		return
	if mode != Mode.VIEW and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		confirm_selection()
		get_viewport().set_input_as_handled()
		return
	if mode != Mode.VIEW and event.keycode == KEY_ESCAPE:
		cancel_selection()
		get_viewport().set_input_as_handled()
		return
	if mode not in [Mode.BUILD, Mode.MOVE, Mode.DEMOLISH]:
		return
	var offset := Vector2i.ZERO
	match event.keycode:
		KEY_LEFT: offset = Vector2i(-1, 0)
		KEY_RIGHT: offset = Vector2i(1, 0)
		KEY_UP: offset = Vector2i(0, -1)
		KEY_DOWN: offset = Vector2i(0, 1)
	if offset == Vector2i.ZERO:
		return
	_move_cell_selection(offset)
	get_viewport().set_input_as_handled()


func _move_cell_selection(offset: Vector2i) -> void:
	if mode not in [Mode.BUILD, Mode.MOVE, Mode.DEMOLISH]:
		return
	if not has_selection:
		if mode != Mode.MOVE:
			selected_cell = Vector3i.ZERO
		has_selection = true
	selected_cell.x = clampi(selected_cell.x + offset.x, BuildRules.MIN_CELL, BuildRules.MAX_CELL)
	selected_cell.z = clampi(selected_cell.z + offset.y, BuildRules.MIN_CELL, BuildRules.MAX_CELL)
	selector.position = Vector3(selected_cell)
	_update_selector()
	selection_changed.emit()


func select_structure(value: int) -> void:
	if value < 0 or value >= structures.size():
		return
	var different: bool = value != index or _move_preview
	_clear_edit_preview()
	index = value
	mode = Mode.BUILD
	if different or selector_container.get_child_count() == 0:
		_update_preview()
	_update_selector()
	selection_changed.emit()


func show_suggestion(value: int, cell: Vector2i) -> void:
	select_structure(value)
	selected_cell = Vector3i(cell.x, 0, cell.y)
	selector.position = Vector3(selected_cell)
	# Guided roads use the same topology preview and atomic commit as drawn roads.
	if structures[index].kind == CityEconomy.ROAD:
		begin_road()
		preview_road(cell, cell)
		return
	has_selection = true
	_update_selector()
	selection_changed.emit()


func set_mode(value: Mode) -> void:
	_clear_edit_preview()
	mode = value
	_update_selector()
	selection_changed.emit()


func cancel_selection() -> void:
	has_selection = false
	set_mode(Mode.VIEW)


func preview_at_screen(position: Vector2) -> void:
	if mode in [Mode.UPGRADE, Mode.EXPAND]:
		return
	var cell: Variant = _screen_cell(position)
	if cell == null:
		return
	selected_cell = cell
	has_selection = true
	selector.position = Vector3(selected_cell)
	_update_selector()
	selection_changed.emit()


func _screen_cell(position: Vector2) -> Variant:
	var world: Variant = screen_ground(position)
	if world == null:
		return null
	return Vector3i(roundi(world.x), 0, roundi(world.z))


## Where a screen point meets the (sculpted) ground, or null.
func screen_ground(position: Vector2) -> Variant:
	return terrain.raycast(view_camera.project_ray_origin(position), view_camera.project_ray_normal(position))


## Built cells and land outside the plot are pinned so sculpting never moves them.
func sync_terrain_pins(force: bool = false) -> void:
	var used: Array[Vector3i] = gridmap.get_used_cells()
	var key: int = hash([used, map.plot_tier])
	if key == _pin_key and not force:
		return
	_pin_key = key
	var cells: Array[Vector2i] = []
	for cell: Vector3i in used:
		cells.append(Vector2i(cell.x, cell.z))
	terrain.set_pins(cells, float(CityDevelopment.plot_size(map.plot_tier)) / 2.0)
	# Cells set straight on the GridMap (fixtures, reviews) still reach the drawing.
	if structures_view != null:
		structures_view.sync()


func rotate_selection() -> void:
	if mode == Mode.ROAD:
		road_horizontal_first = not road_horizontal_first
		if _road_started:
			preview_road(road_anchor, _road_end)
		return
	if mode not in [Mode.BUILD, Mode.MOVE]:
		return
	selector.rotate_y(PI / 2.0)
	selection_changed.emit()


func selection_error() -> String:
	if mode == Mode.EXPAND:
		if map.plot_tier != _expansion_tier:
			return "Khu đất đã thay đổi. Hãy chọn lại phương án mở đất."
		return str(CityDevelopment.expansion_plan(map).error)
	if mode == Mode.UPGRADE:
		if selected_cell != _upgrade_cell or gridmap.get_cell_item(_upgrade_cell) != _upgrade_source or gridmap.get_cell_item_orientation(_upgrade_cell) != _upgrade_orientation:
			return "Căn nhà gốc đã thay đổi. Hãy chọn lại."
		var plan: Dictionary = upgrade_plan()
		if int(plan.target) != _upgrade_target:
			return "Phương án nâng cấp đã thay đổi. Hãy chọn lại."
		return str(plan.error)
	if mode == Mode.ROAD:
		if _road_started and (not BuildRules.contains(road_anchor) or not BuildRules.contains(_road_end)):
			return "Vị trí nằm ngoài khu đất."
		return str(road_plan().error)
	if mode == Mode.MOVE:
		if _move_item == -1 or gridmap.get_cell_item(_move_source) != _move_item or gridmap.get_cell_item_orientation(_move_source) != _move_orientation:
			return "Công trình gốc đã thay đổi. Hãy chọn lại."
		if not has_selection:
			return "Chạm một ô đất trống để chuyển đến."
		if selected_cell == _move_source:
			return "Chọn vị trí khác với chỗ cũ."
		if not BuildRules.contains(Vector2i(selected_cell.x, selected_cell.z)):
			return "Vị trí nằm ngoài khu đất."
		if not CityDevelopment.owns(map, Vector2i(selected_cell.x, selected_cell.z)):
			return "Ô đất này chưa được mở. Chọn Đất để xem mở rộng."
		var move_error: String = BuildRules.placement_error(Vector2i(selected_cell.x, selected_cell.z), gridmap.get_cell_item(selected_cell) != -1, map.cash, 0)
		return move_error if not move_error.is_empty() else site_error(Vector2i(selected_cell.x, selected_cell.z), _move_item)
	if not has_selection:
		return "Chạm một ô đất để chọn vị trí."
	if not BuildRules.contains(Vector2i(selected_cell.x, selected_cell.z)):
		return "Vị trí nằm ngoài khu đất."
	if not CityDevelopment.owns(map, Vector2i(selected_cell.x, selected_cell.z)):
		return "Ô đất này chưa được mở. Chọn Đất để xem mở rộng."
	if mode == Mode.DEMOLISH:
		if _is_entrance(selected_cell):
			return "Giữ lại đường vào thành phố để cư dân có thể đến ở."
		return "Chọn công trình muốn bán." if gridmap.get_cell_item(selected_cell) == -1 else ""
	if not map.is_creative() and map.peak_population < structures[index].unlock_population:
		return "Mở khóa khi thành phố có %d cư dân." % structures[index].unlock_population
	var error: String = BuildRules.placement_error(Vector2i(selected_cell.x, selected_cell.z), gridmap.get_cell_item(selected_cell) != -1, map.cash, 0 if map.is_creative() else structures[index].price)
	return error if not error.is_empty() else site_error(Vector2i(selected_cell.x, selected_cell.z), index)


## Why the land itself refuses `item` on `cell` (water, a cliff against a built
## neighbour), or "". Roads never refuse: they cut, fill or bridge.
func site_error(cell: Vector2i, item: int) -> String:
	if item < 0 or item >= structures.size() or structures[item].kind == CityEconomy.ROAD:
		return ""
	return str(CityGroundworks.pad_plan(terrain, cell, _built_cells(cell)).error)


## The built side neighbours of `cell` (all a pad needs to know).
func _built_cells(cell: Vector2i) -> Dictionary:
	var built: Dictionary = {}
	for side: Vector2i in CityGroundworks.SIDES:
		if gridmap.get_cell_item(Vector3i(cell.x + side.x, 0, cell.y + side.y)) != -1:
			built[cell + side] = true
	return built


func _road_cells_built() -> Dictionary:
	var roads: Dictionary = {}
	for position: Vector3i in gridmap.get_used_cells():
		if structures[gridmap.get_cell_item(position)].kind == CityEconomy.ROAD:
			roads[Vector2i(position.x, position.z)] = true
	return roads


## Free earthworks just before `item` lands on `cell`: a levelled pad for buildings,
## a one-cell road patch (or bridge) for road tiles. Flat land is left untouched.
func _prepare_ground(cell: Vector2i, item: int) -> void:
	sync_terrain_pins()
	if structures[item].kind == CityEconomy.ROAD:
		var single: Array[Vector2i] = [cell]
		CityGroundworks.shape_road(terrain, CityGroundworks.plan_road(terrain, single, _road_cells_built()))
	else:
		CityGroundworks.level_pad(terrain, cell, float(CityGroundworks.pad_plan(terrain, cell, _built_cells(cell)).height))


## Height the selector and its ghost sit at: the structure already there, else the
## pad a building would get (never below the land, never under water).
func _ground_y(cell: Vector3i) -> float:
	var key := Vector2i(cell.x, cell.z)
	if not BuildRules.contains(key):
		return 0.0
	if gridmap.get_cell_item(cell) != -1 and mode != Mode.MOVE:
		return structures_view.cell_y(key)
	var pad: Dictionary = CityGroundworks.pad_plan(terrain, key, _built_cells(key))
	return maxf(float(pad.height), terrain.cell_range(key).y)


func confirm_selection() -> void:
	if mode == Mode.VIEW:
		return
	var reason: String = selection_error()
	if not reason.is_empty():
		notice.emit(reason)
		return
	var single_build: bool = mode == Mode.BUILD
	var built_cell := Vector2i(selected_cell.x, selected_cell.z)
	var built_item: int = index
	if mode == Mode.EXPAND:
		var plan: Dictionary = CityDevelopment.expansion_plan(map)
		map.cash -= int(plan.cost)
		map.plot_tier = int(plan.next_tier)
		_clear_edit_preview()
		mode = Mode.VIEW
		has_selection = false
		notice.emit("Đã mở khu đất %d × %d · -$%d" % [plan.new_size, plan.new_size, plan.cost])
		Audio.play("sounds/placement-a.ogg", -20)
	elif mode == Mode.UPGRADE:
		var plan: Dictionary = upgrade_plan()
		map.cash -= int(plan.cost)
		gridmap.set_cell_item(_upgrade_cell, _upgrade_target, _upgrade_orientation)
		feedback.upgraded(Vector2i(_upgrade_cell.x, _upgrade_cell.z))
		_clear_edit_preview()
		mode = Mode.VIEW
		notice.emit("Đã nâng cấp nhà · Miễn phí" if map.is_creative() else "Đã nâng cấp nhà · -$%d" % plan.cost)
		Audio.play("sounds/placement-a.ogg", -20)
	elif mode == Mode.ROAD:
		var plan: Dictionary = road_plan()
		map.cash -= int(plan.cost)
		sync_terrain_pins()
		CityGroundworks.shape_road(terrain, CityGroundworks.plan_road(terrain, road_cells, _road_cells_built()))
		for update: Dictionary in plan.updates:
			gridmap.set_cell_item(Vector3i(update.cell.x, 0, update.cell.y), int(update.item), gridmap.get_orthogonal_index_from_basis(Basis(Vector3.UP, float(update.turn) * PI / 2.0)))
		notice.emit("Đã xây miễn phí %d ô đường" % plan.new_cells.size() if map.is_creative() else "Đã xây %d ô đường · -$%d" % [plan.new_cells.size(), plan.cost])
		clear_road_preview()
		Audio.play("sounds/placement-a.ogg", -20)
	elif mode == Mode.MOVE:
		_prepare_ground(Vector2i(selected_cell.x, selected_cell.z), _move_item)
		gridmap.set_cell_item(selected_cell, _move_item, gridmap.get_orthogonal_index_from_basis(selector.basis))
		gridmap.set_cell_item(_move_source, GridMap.INVALID_CELL_ITEM)
		feedback.placed(Vector2i(selected_cell.x, selected_cell.z))
		_clear_edit_preview()
		mode = Mode.VIEW
		Audio.play("sounds/placement-a.ogg", -20)
		notice.emit("Đã di chuyển công trình · Miễn phí")
	elif mode == Mode.DEMOLISH:
		var previous: int = gridmap.get_cell_item(selected_cell)
		var amount: int = 0 if map.is_creative() else BuildRules.refund(structures[previous].price)
		map.cash = mini(2000000000, map.cash + amount)
		feedback.demolishing(selected_cell)
		gridmap.set_cell_item(selected_cell, GridMap.INVALID_CELL_ITEM)
		Audio.play("sounds/removal-a.ogg", -20)
		notice.emit("Đã dỡ bỏ công trình · Miễn phí" if map.is_creative() else "Đã bán công trình · +$%d" % amount)
	else:
		var price: int = 0 if map.is_creative() else structures[index].price
		map.cash -= price
		_prepare_ground(Vector2i(selected_cell.x, selected_cell.z), index)
		gridmap.set_cell_item(selected_cell, index, gridmap.get_orthogonal_index_from_basis(selector.basis))
		Audio.play("sounds/placement-a.ogg, sounds/placement-b.ogg", -20)
		feedback.placed(Vector2i(selected_cell.x, selected_cell.z))
		notice.emit("Đã xây công trình · Miễn phí" if map.is_creative() else "Đã xây công trình · -$%d" % price)
	# Demolished cells unpin (the land stays as it is) and lose any bridge deck.
	sync_terrain_pins()
	structures_view.sync()
	_mark_dirty()
	_rebuild_economy()
	_advance_progress(false)
	_update_selector()
	changed.emit()
	selection_changed.emit()
	if single_build:
		placement_committed.emit(built_cell, built_item)


func upgrade_plan() -> Dictionary:
	var cell: Vector3i = _upgrade_cell if mode == Mode.UPGRADE else selected_cell
	return CityDevelopment.upgrade_plan(snapshot(), structures, Vector2i(cell.x, cell.z))


func begin_upgrade() -> void:
	if mode != Mode.VIEW or not has_selection:
		return
	var plan: Dictionary = upgrade_plan()
	if int(plan.target) < 0:
		notice.emit(str(plan.error))
		return
	_clear_edit_preview()
	_upgrade_cell = selected_cell
	_upgrade_source = int(plan.source)
	_upgrade_target = int(plan.target)
	_upgrade_orientation = int(plan.orientation)
	index = _upgrade_target
	mode = Mode.UPGRADE
	selector.position = Vector3(_upgrade_cell)
	selector.basis = gridmap.get_basis_with_orthogonal_index(_upgrade_orientation)
	_update_preview()
	selection_changed.emit()


func begin_expansion() -> void:
	_clear_edit_preview()
	mode = Mode.EXPAND
	has_selection = false
	_expansion_tier = map.plot_tier
	_update_selector()
	selection_changed.emit()


func _is_entrance(cell: Vector3i) -> bool:
	var item: int = gridmap.get_cell_item(cell)
	return cell == Vector3i.ZERO and item >= 0 and structures[item].kind == CityEconomy.ROAD


func begin_move() -> void:
	if mode != Mode.VIEW or not has_selection:
		return
	var item: int = gridmap.get_cell_item(selected_cell)
	if item < 0:
		return
	if _is_entrance(selected_cell):
		notice.emit("Giữ lại đường vào thành phố để cư dân có thể đến ở.")
		return
	_clear_edit_preview()
	_move_source = selected_cell
	_move_item = item
	_move_orientation = gridmap.get_cell_item_orientation(selected_cell)
	index = item
	mode = Mode.MOVE
	has_selection = false
	_update_preview()
	selector.basis = gridmap.get_basis_with_orthogonal_index(_move_orientation)
	_update_selector()
	selection_changed.emit()


func begin_road() -> void:
	set_mode(Mode.ROAD)
	has_selection = false
	road_horizontal_first = true
	selection_changed.emit()


func road_stroke_started(position: Vector2) -> void:
	var cell: Variant = _screen_cell(position)
	if mode == Mode.ROAD and cell != null:
		road_anchor = Vector2i(cell.x, cell.z)
		preview_road(road_anchor, road_anchor)


func road_stroke_updated(position: Vector2) -> void:
	var cell: Variant = _screen_cell(position)
	if mode == Mode.ROAD and _road_started and cell != null:
		var end := Vector2i(cell.x, cell.z)
		if end != _road_end:
			preview_road(road_anchor, end)


func preview_road(start: Vector2i, finish: Vector2i) -> void:
	if mode != Mode.ROAD:
		return
	road_anchor = start
	_road_end = finish
	_road_started = true
	road_cells = CityBuildTools.road_path(start, finish, road_horizontal_first)
	has_selection = not road_cells.is_empty()
	_update_selector()
	selection_changed.emit()


func road_plan() -> Dictionary:
	return CityBuildTools.road_plan(snapshot(), structures, road_cells)


func clear_road_preview() -> void:
	road_cells.clear()
	_road_started = false
	has_selection = false
	_road_ghost_key = ""
	for ghost: MeshInstance3D in _road_ghosts:
		ghost.hide()
	selection_changed.emit()


func _clear_edit_preview() -> void:
	road_cells.clear()
	_road_started = false
	_move_item = -1
	_upgrade_source = -1
	_upgrade_target = -1
	_expansion_tier = -1
	_road_ghost_key = ""
	for ghost: MeshInstance3D in _road_ghosts:
		ghost.hide()


func _update_road_preview() -> void:
	var plan: Dictionary = road_plan()
	var updates: Array = plan.updates
	_road_material.albedo_color = Color(0.2, 0.95, 0.6, 0.7) if selection_error().is_empty() else Color(1.0, 0.2, 0.15, 0.7)
	# An obstructed route is still visible, entirely red, without touching its cells.
	if updates.is_empty():
		for cell: Vector2i in road_cells:
			updates.append({"cell": cell, "item": 0, "turn": 0})
	if _road_ghosts.is_empty():
		var created := MeshInstance3D.new()
		created.name = "RoadGhost"
		created.material_override = _road_material
		created.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(created)
		_road_ghosts.append(created)
	var ghost: MeshInstance3D = _road_ghosts[0]
	var key: String = "%s|%s" % [updates, road_cells]
	if key != _road_ghost_key:
		_road_ghost_key = key
		ghost.mesh = _road_ghost_mesh(updates)
	ghost.visible = ghost.mesh != null


## One mesh for the whole route preview: every tile bent onto the planned road
## surface (or a bridge deck), lifted wherever the land is still higher, so the
## ghost reads as one continuous ribbon that never hides inside a hill.
func _road_ghost_mesh(updates: Array) -> Mesh:
	var works: Dictionary = CityGroundworks.plan_road(terrain, road_cells, _road_cells_built())
	var target: Dictionary = CityMeshBaker.new_target()
	for update: Dictionary in updates:
		var cell: Vector2i = update.cell
		var corners: PackedFloat32Array
		if works.bridges.has(cell):
			var deck: float = float(works.bridges[cell])
			corners = PackedFloat32Array([deck, deck, deck, deck])
		elif works.corners.has(cell):
			corners = (works.corners[cell] as PackedFloat32Array).duplicate()
			var land: PackedFloat32Array = terrain.cell_corners(cell)
			for k: int in range(4):
				corners[k] = maxf(corners[k], land[k])
		else:
			corners = structures_view.corners(cell)
		for k: int in range(4):
			corners[k] += 0.08
		var mesh: Mesh = gridmap.mesh_library.get_item_mesh(int(update.item))
		for entry: Dictionary in CityMeshBaker.oriented_surfaces(mesh, Basis(Vector3.UP, float(update.turn) * PI / 2.0), CityMeshBaker.is_twisted(corners)):
			CityMeshBaker.append_deformed(target, entry, cell.x, cell.y, corners)
	return CityMeshBaker.commit(target)


func snapshot() -> DataMap:
	var result := DataMap.new()
	map.copy_progress_to(result)
	for position: Vector3i in gridmap.get_used_cells():
		var cell := DataStructure.new()
		cell.position = Vector2i(position.x, position.z)
		cell.orientation = gridmap.get_cell_item_orientation(position)
		cell.structure = gridmap.get_cell_item(position)
		result.structures.append(cell)
	result.terrain_heights = terrain.export_heights()
	result.water_level = terrain.water_level
	return result


func save_city(quiet: bool = false) -> Error:
	_finish_write()
	if map.play_mode != active_slot or not CitySlots.MODES.has(active_slot):
		notice.emit("Chưa lưu: chế độ thành phố không khớp bản lưu đang mở.")
		return ERR_INVALID_DATA
	var error: Error = SaveStore.write(save_path, snapshot(), structures)
	if error == OK:
		_dirty = false
		_save_debounce.stop()
		if not quiet:
			notice.emit("Đã lưu thành phố.")
	else:
		notice.emit("Chưa lưu được thành phố. Hãy thử lại.")
	return error


func load_city() -> bool:
	_finish_write()
	var loaded: DataMap = SaveStore.read_file(save_path, structures, active_slot)
	var recovered: bool = false
	if loaded == null:
		loaded = SaveStore.read_file(save_path + ".bak", structures, active_slot)
		recovered = loaded != null
	if loaded == null:
		notice.emit("Chưa có bản lưu hợp lệ. Thành phố hiện tại được giữ lại.")
		return false
	_apply_map(loaded)
	notice.emit("Đã khôi phục bản dự phòng." if recovered else "Đã mở thành phố.")
	return true


func switch_city(play_mode: String, target_path: String, create_new: bool = false) -> bool:
	_finish_write()
	if not CitySlots.MODES.has(play_mode) or target_path.is_empty():
		return false
	if play_mode != active_slot and ProjectSettings.globalize_path(target_path).simplify_path() == ProjectSettings.globalize_path(save_path).simplify_path():
		notice.emit("Không thể dùng chung file lưu cho hai chế độ.")
		return false
	# Checkpoint first. A failed save must never abandon the city being edited.
	if _dirty and save_city(true) != OK:
		notice.emit("Chưa chuyển thành phố vì chưa lưu được thay đổi hiện tại.")
		return false
	var loaded: DataMap
	var recovered: bool = false
	if create_new:
		loaded = _fresh_city(play_mode)
		if loaded == null or SaveStore.write(target_path, loaded, structures) != OK:
			notice.emit("Chưa tạo được thành phố. Thành phố hiện tại được giữ lại.")
			return false
	else:
		loaded = SaveStore.read_file(target_path, structures, play_mode)
		if loaded == null:
			loaded = SaveStore.read_file(target_path + ".bak", structures, play_mode)
			recovered = loaded != null
		if loaded == null:
			notice.emit("Bản lưu không hợp lệ hoặc khác chế độ. Thành phố hiện tại được giữ lại.")
			return false
	active_slot = play_mode
	save_path = target_path
	_apply_map(loaded)
	if create_new and settle_ground():
		_mark_dirty()
	notice.emit("Đã khôi phục bản dự phòng · " + str(CitySlots.NAMES[play_mode]) if recovered else "Đã mở · " + str(CitySlots.NAMES[play_mode]))
	return true


func load_sample() -> bool:
	return switch_city("showcase", save_path.get_base_dir().path_join("city-showcase-v1.json"), true)


func _fresh_city(play_mode: String) -> DataMap:
	if play_mode != "showcase":
		var result := DataMap.new()
		result.play_mode = play_mode
		result.plot_tier = CityDevelopment.max_tier() if result.is_creative() else 0
		result.cash = 0 if result.is_creative() else 10000
		for x: int in range(-1, 2):
			var cell := DataStructure.new()
			cell.position = Vector2i(x, 0)
			cell.structure = 0
			cell.orientation = gridmap.get_orthogonal_index_from_basis(Basis(Vector3.UP, PI / 2.0))
			result.structures.append(cell)
		# New cities start on gentle natural land; the sample city and old saves stay flat.
		result.terrain_heights = TerrainGen.generate()
		return result
	# Only load the trusted sample bundled with the project, never user resources.
	var source := load("res://sample map/map.res") as DataMap
	if source == null:
		notice.emit("Không mở được thành phố mẫu.")
		return null
	var loaded := source.duplicate(true) as DataMap
	loaded.play_mode = "showcase"
	loaded.plot_tier = CityDevelopment.max_tier()
	loaded.cash = 0
	loaded.completed_objectives.clear()
	loaded.seen_stories.clear()
	for cell: DataStructure in loaded.structures:
		if cell.structure < 0 or cell.structure >= structures.size() or not BuildRules.contains(cell.position):
			notice.emit("Bản đồ mẫu không phù hợp với khu đất.")
			return null
	return loaded


func new_city() -> void:
	_apply_map(_fresh_city(active_slot))
	settle_ground()
	_mark_dirty()
	changed.emit()


func _apply_map(loaded: DataMap) -> void:
	_finish_write()
	gridmap.clear()
	map = loaded
	for cell: DataStructure in loaded.structures:
		gridmap.set_cell_item(Vector3i(cell.position.x, 0, cell.position.y), cell.structure, cell.orientation)
	terrain.load_heights(loaded.terrain_heights, loaded.water_level)
	sync_terrain_pins(true)
	structures_view.rebuild_all()
	_dirty = false
	_save_debounce.stop()
	_elapsed = 0.0
	has_selection = false
	feedback.clear_effects()
	_rebuild_economy()
	set_mode(Mode.VIEW)
	changed.emit()


## Earthworks for structures that were placed before the land was shaped (a brand-new
## city on natural terrain): roads become their patches, buildings their pads, as if
## built one by one outward from the entrance. Flat land is untouched. Only for new
## cities: on a lived-in city every built cell is already settled and pinned.
## Returns true when any land moved.
func settle_ground() -> bool:
	if terrain.is_flat_map():
		return false
	var half: float = float(CityDevelopment.plot_size(map.plot_tier)) / 2.0
	var cells: Array[Vector2i] = []
	for position: Vector3i in gridmap.get_used_cells():
		cells.append(Vector2i(position.x, position.z))
	var roads: Dictionary = _road_cells_built()
	# Roads first, then everything else; each group outward from the entrance.
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if roads.has(a) != roads.has(b):
			return roads.has(a)
		return a.length_squared() < b.length_squared())
	var settled: Array[Vector2i] = []
	var settled_roads: Dictionary = {}
	var moved: bool = false
	terrain.set_pins(settled, half)
	for cell: Vector2i in cells:
		if roads.has(cell):
			var single: Array[Vector2i] = [cell]
			moved = CityGroundworks.shape_road(terrain, CityGroundworks.plan_road(terrain, single, settled_roads)) or moved
			settled_roads[cell] = true
		else:
			var neighbours: Dictionary = {}
			for side: Vector2i in CityGroundworks.SIDES:
				if settled.has(cell + side):
					neighbours[cell + side] = true
			moved = CityGroundworks.level_pad(terrain, cell, float(CityGroundworks.pad_plan(terrain, cell, neighbours).height)) or moved
		settled.append(cell)
		terrain.set_pins(settled, half)
	terrain.clear_undo()
	sync_terrain_pins(true)
	structures_view.sync()
	return moved


func _update_preview() -> void:
	for child: Node in selector_container.get_children():
		selector_container.remove_child(child)
		child.queue_free()
	_move_preview = mode in [Mode.MOVE, Mode.UPGRADE]
	var model: Node3D
	if _move_preview:
		var ghost := MeshInstance3D.new()
		ghost.mesh = gridmap.mesh_library.get_item_mesh(index)
		ghost.material_override = _move_material
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model = ghost
	else:
		model = structures[index].model.instantiate() as Node3D
	selector_container.add_child(model)
	model.position.y = 0.05
	_update_selector()


func _update_selector() -> void:
	selector.position.y = _ground_y(selected_cell)
	selector.visible = mode in [Mode.BUILD, Mode.DEMOLISH, Mode.MOVE, Mode.UPGRADE] and has_selection
	selector_container.visible = mode in [Mode.BUILD, Mode.MOVE, Mode.UPGRADE]
	if mode == Mode.ROAD:
		_update_road_preview()
	var sprite := selector.get_node("Sprite") as Sprite3D
	sprite.modulate = Color(0.4, 1.0, 0.7) if selection_error().is_empty() else Color(1.0, 0.35, 0.3)
	_move_material.albedo_color = Color(0.2, 0.95, 0.6, 0.65) if selection_error().is_empty() else Color(1.0, 0.2, 0.15, 0.65)
	if mode == Mode.UPGRADE and selection_error().is_empty():
		_move_material.albedo_color = Color(1.0, 0.72, 0.18, 0.65)
	if feedback != null:
		feedback.show_coverage(Vector2i(selected_cell.x, selected_cell.z), economy.connected_home_cells, mode == Mode.BUILD and has_selection and structures[index].kind == CityEconomy.PARK)
		var item: int = gridmap.get_cell_item(selected_cell) if mode == Mode.VIEW and has_selection else -1
		if item >= 0 and structures[item].kind == CityEconomy.HOUSING:
			var height := gridmap.mesh_library.get_item_mesh(item).get_aabb().end.y
			var pad: float = structures_view.cell_y(Vector2i(selected_cell.x, selected_cell.z)) if structures_view != null else 0.0
			feedback.explain_home(Vector3(selected_cell) + Vector3.UP * (height + pad), home_hint())
		else:
			feedback.explain_home(Vector3.ZERO, "")


func _get_mesh(scene: PackedScene) -> Mesh:
	return CityMeshBaker.bake(scene)


func _autosave() -> void:
	_finish_write()
	if _dirty:
		save_city(true)


func _periodic_save(force: bool = false) -> void:
	if not force and (not _dirty or (_writer != null and _writer.is_alive())):
		return
	_finish_write()
	_write_started = Time.get_ticks_usec()
	if map.play_mode != active_slot or not CitySlots.MODES.has(active_slot):
		checkpoint_finished.emit(ERR_INVALID_DATA, 0, 0)
		return
	# Edits replace the immutable cell snapshot in _rebuild_economy. Only
	# progress changes between edits. The worker never touches the scene tree.
	var state := DataMap.new()
	map.copy_progress_to(state)
	state.structures = _save_cells
	_writer = Thread.new()
	var error := _writer.start(SaveStore.write.bind(save_path, state, structures))
	if error != OK:
		_writer = null
		var result := save_city(true)
		var duration := Time.get_ticks_usec() - _write_started
		checkpoint_finished.emit(result, duration, duration)
		return
	_dispatch_us = Time.get_ticks_usec() - _write_started
	# A later edit sets this again. A successful older save must not clear it.
	_dirty = false


func _finish_write() -> void:
	if _writer == null:
		return
	var error: int = _writer.wait_to_finish()
	_writer = null
	if error != OK:
		_dirty = true
		notice.emit("Chưa lưu được thành phố. Hãy thử lại.")
	checkpoint_finished.emit(error, _dispatch_us, Time.get_ticks_usec() - _write_started)


func _exit_tree() -> void:
	_finish_write()


func _mark_dirty() -> void:
	_dirty = true
	if OS.has_feature("ios"):
		# Commit after the edit and its rewards, before a possible suspension.
		call_deferred("_autosave")
	_save_debounce.start()


func _rebuild_economy() -> void:
	var state: DataMap = snapshot()
	_save_cells = state.structures
	economy.rebuild(state, structures)
	_offline_sources.clear()
	for entry: DataStructure in state.structures:
		var kind: int = structures[entry.structure].kind
		if kind in [CityEconomy.POWER, CityEconomy.WATER] and not economy._next_to_road(entry.position):
			_offline_sources[kind] = true
	life.rebuild(state, economy)
	CityScenario.validate_stability(map, economy)
	if map.population <= economy.target_population:
		map.shortage_seconds = 0


func _advance_progress(settled: bool) -> void:
	var reward: int = CityScenario.advance(map, economy, settled)
	if reward > 0:
		Audio.cue("objective")
		notice.emit("Hoàn thành mục tiêu · +$%d" % reward)
		_dirty = true
		# Commit rewards before presenting their story, including on app interruption.
		_autosave()


func acknowledge_story(id: String) -> bool:
	if not CityScenario.acknowledge(map, id):
		return false
	_mark_dirty()
	_autosave()
	return true


func placement_advice() -> String:
	if mode == Mode.ROAD:
		return "Một ngón vẽ tuyến · Hai ngón kéo camera/thu phóng · Đổi góc để đổi hướng rẽ"
	if mode == Mode.MOVE and has_selection:
		var projected_map: DataMap = snapshot()
		for cell: DataStructure in projected_map.structures:
			if cell.position == Vector2i(_move_source.x, _move_source.z):
				cell.position = Vector2i(selected_cell.x, selected_cell.z)
				break
		var projected := CityEconomy.new()
		projected.rebuild(projected_map, structures)
		if projected.target_population < map.population:
			return "Miễn phí · Sau chuyển sẽ thiếu chỗ/dịch vụ cho %d người · Có 20 giây khôi phục" % (map.population - projected.target_population)
		if structures[index].kind in [CityEconomy.HOUSING, CityEconomy.POWER, CityEconomy.WATER, CityEconomy.COMMERCE] and not projected._next_to_road(Vector2i(selected_cell.x, selected_cell.z)):
			return "Miễn phí · Vị trí mới chưa cạnh đường vào, công trình sẽ chưa hoạt động"
		return "Miễn phí · Xác nhận để chuyển, hủy để giữ chỗ cũ"
	if mode not in [Mode.BUILD, Mode.MOVE]:
		return ""
	var structure: Structure = structures[index]
	if not has_selection:
		return ""
	if structure.kind == CityEconomy.PARK:
		var served: int = 0
		for home: Vector2i in economy.connected_home_cells:
			if CityEconomy.park_covers(Vector2i(selected_cell.x, selected_cell.z), home):
				served += 1
		if CityEconomy.is_landmark(structure) and not map.is_creative():
			return "Phục vụ %d nhà trong 3 ô · Du lịch +$%d/kỳ khi cạnh đường đã nối" % [served, structure.income]
		return "Phục vụ %d nhà trong 3 ô · Vùng xanh là phạm vi tác dụng" % served
	if structure.kind in [CityEconomy.HOUSING, CityEconomy.POWER, CityEconomy.WATER, CityEconomy.COMMERCE]:
		if not economy._next_to_road(Vector2i(selected_cell.x, selected_cell.z)):
			return "Vị trí này chưa cạnh đường vào · Công trình chưa hoạt động khi xây"
		if structure.kind in [CityEconomy.POWER, CityEconomy.WATER]:
			return "Công suất %d người · Miễn phí vận hành" % structure.capacity if map.is_creative() else "Công suất %d người · Vận hành $%d mỗi kỳ" % [structure.capacity, structure.upkeep]
		if structure.kind == CityEconomy.COMMERCE:
			return "Trang trí thương mại · Không thu/chi tiền trong chế độ tự do" if map.is_creative() else "Doanh thu tối đa $%d/kỳ · Phụ thuộc nhu cầu cư dân" % structure.income
		return "Sức chứa %d người · Miễn phí vận hành" % structure.capacity if map.is_creative() else "Sức chứa %d người · Vận hành $%d mỗi kỳ" % [structure.capacity, structure.upkeep]
	return ""


func sale_advice() -> String:
	if mode != Mode.DEMOLISH or not selection_error().is_empty():
		return ""
	var preview: DataMap = snapshot()
	for cell: DataStructure in preview.structures:
		if cell.position == Vector2i(selected_cell.x, selected_cell.z):
			preview.structures.erase(cell)
			break
	var projected := CityEconomy.new()
	projected.rebuild(preview, structures)
	if projected.target_population < map.population:
		return "Bán sẽ thiếu chỗ/dịch vụ cho %d người · Có 20 giây khôi phục trước khi dân rời đi" % (map.population - projected.target_population)
	return "Dỡ bỏ miễn phí · Không hoàn tiền trong chế độ tự do" if map.is_creative() else "Hoàn lại 50%% giá xây · Chi phí vận hành sau bán $%d/kỳ" % projected.upkeep


func home_hint() -> String:
	var cell := Vector2i(selected_cell.x, selected_cell.z)
	if not economy._next_to_road(cell):
		return "Thiếu đường\nNối sát nhà về lối vào"
	# Utilities are shared. Never invent a per-house occupancy value.
	var source: int = CityEconomy.POWER if economy.power <= economy.water else CityEconomy.WATER
	var name := "điện" if source == CityEconomy.POWER else "nước"
	if economy.target_population < economy.housing_capacity:
		if _offline_sources.has(source):
			return "Thiếu %s\nNối đường vào trạm %s" % [name, name]
		return "Thiếu %s\nĐặt trạm %s cạnh đường nối" % [name, name]
	if map.population == 0 and economy.target_population > 0:
		return "Đủ dịch vụ\nĐang đón cư dân"
	return ""


func describe_selected() -> String:
	var item: int = gridmap.get_cell_item(selected_cell)
	if item == -1:
		return ""
	var structure: Structure = structures[item]
	var status: String = "Đã nối đường" if economy._next_to_road(Vector2i(selected_cell.x, selected_cell.z)) else "Chưa nối đường vào"
	if structure.kind == CityEconomy.ROAD:
		status = "Đường đã nối" if economy.connected_roads.has(Vector2i(selected_cell.x, selected_cell.z)) else "Đoạn đường chưa nối vào thành phố"
	elif structure.kind == CityEconomy.HOUSING:
		var hint := home_hint()
		status = economy.need(map) if hint.is_empty() else hint.replace("\n", " · ")
	elif CityEconomy.is_landmark(structure) and not map.is_creative():
		return "%s · Du lịch +$%d/kỳ · Chi phí $%d/10 giây" % [status, structure.income if status == "Đã nối đường" else 0, structure.upkeep]
	elif structure.kind == CityEconomy.COMMERCE:
		return status + " · Trang trí thương mại, không thu/chi tiền" if map.is_creative() else "%s · Toàn thành phố có $%d nhu cầu/$%d năng lực bán hàng mỗi kỳ" % [status, economy.commercial_revenue(map.population), economy.commercial_income]
	return "%s · Công suất/sức chứa %d · Miễn phí" % [status, structure.capacity] if map.is_creative() else "%s · Công suất/sức chứa %d · Chi phí $%d/10 giây" % [status, structure.capacity, structure.upkeep]


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_node_ready():
			_autosave()
