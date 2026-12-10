extends Node3D

signal changed
signal selection_changed
signal notice(message: String)

enum Mode { VIEW, BUILD, DEMOLISH }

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
var input_enabled: bool = true
var simulation_enabled: bool = false
var economy := CityEconomy.new()
var _dirty: bool = false
var _elapsed: float = 0.0
var _save_debounce: Timer
var feedback: CityFeedback
var life: CityLife


func _ready() -> void:
	var library := MeshLibrary.new()
	for item: int in range(structures.size()):
		library.create_item(item)
		library.set_item_mesh(item, _get_mesh(structures[item].model))
	gridmap.mesh_library = library
	_update_preview()
	var timer := Timer.new()
	timer.wait_time = 20.0
	timer.timeout.connect(_autosave)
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
	_rebuild_economy()


func _process(delta: float) -> void:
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
		_dirty = true
		_update_selector()
		changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event.is_action_pressed("structure_next"):
		select_structure(wrapi(index + 1, 0, structures.size()))
	elif event.is_action_pressed("structure_previous"):
		select_structure(wrapi(index - 1, 0, structures.size()))
	elif event.is_action_pressed("rotate"):
		rotate_selection()
	elif event.is_action_pressed("demolish"):
		set_mode(Mode.DEMOLISH)
	elif event.is_action_pressed("save"):
		save_city()
	elif event.is_action_pressed("load"):
		load_city()
	elif event.is_action_pressed("load_resources"):
		load_sample()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			confirm_selection()
		elif event.keycode == KEY_ESCAPE:
			cancel_selection()


func select_structure(value: int) -> void:
	if value < 0 or value >= structures.size():
		return
	var different: bool = value != index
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
	has_selection = true
	_update_selector()
	selection_changed.emit()


func set_mode(value: Mode) -> void:
	mode = value
	_update_selector()
	selection_changed.emit()


func cancel_selection() -> void:
	has_selection = false
	set_mode(Mode.VIEW)


func preview_at_screen(position: Vector2) -> void:
	var plane := Plane(Vector3.UP, 0.0)
	var world: Variant = plane.intersects_ray(view_camera.project_ray_origin(position), view_camera.project_ray_normal(position))
	if world == null:
		return
	selected_cell = Vector3i(roundi(world.x), 0, roundi(world.z))
	has_selection = true
	selector.position = Vector3(selected_cell)
	_update_selector()
	selection_changed.emit()


func rotate_selection() -> void:
	if mode != Mode.BUILD:
		return
	selector.rotate_y(PI / 2.0)
	selection_changed.emit()


func selection_error() -> String:
	if not has_selection:
		return "Chạm một ô đất để chọn vị trí."
	if not BuildRules.contains(Vector2i(selected_cell.x, selected_cell.z)):
		return "Vị trí nằm ngoài khu đất."
	if mode == Mode.DEMOLISH:
		if selected_cell == Vector3i.ZERO and gridmap.get_cell_item(selected_cell) == 0:
			return "Giữ lại đường vào thành phố để cư dân có thể đến ở."
		return "Chọn công trình muốn bán." if gridmap.get_cell_item(selected_cell) == -1 else ""
	if map.peak_population < structures[index].unlock_population:
		return "Mở khóa khi thành phố có %d cư dân." % structures[index].unlock_population
	return BuildRules.placement_error(Vector2i(selected_cell.x, selected_cell.z), gridmap.get_cell_item(selected_cell) != -1, map.cash, structures[index].price)


func confirm_selection() -> void:
	if mode == Mode.VIEW:
		return
	var reason: String = selection_error()
	if not reason.is_empty():
		notice.emit(reason)
		return
	if mode == Mode.DEMOLISH:
		var previous: int = gridmap.get_cell_item(selected_cell)
		var amount: int = BuildRules.refund(structures[previous].price)
		map.cash = mini(2000000000, map.cash + amount)
		gridmap.set_cell_item(selected_cell, GridMap.INVALID_CELL_ITEM)
		Audio.play("sounds/removal-a.ogg", -20)
		notice.emit("Đã bán công trình · +$%d" % amount)
	else:
		map.cash -= structures[index].price
		gridmap.set_cell_item(selected_cell, index, gridmap.get_orthogonal_index_from_basis(selector.basis))
		Audio.play("sounds/placement-a.ogg, sounds/placement-b.ogg", -20)
		feedback.placed(Vector2i(selected_cell.x, selected_cell.z))
		notice.emit("Đã xây công trình · -$%d" % structures[index].price)
	_mark_dirty()
	_rebuild_economy()
	_advance_progress(false)
	_update_selector()
	changed.emit()
	selection_changed.emit()


func snapshot() -> DataMap:
	var result := DataMap.new()
	map.copy_progress_to(result)
	for position: Vector3i in gridmap.get_used_cells():
		var cell := DataStructure.new()
		cell.position = Vector2i(position.x, position.z)
		cell.orientation = gridmap.get_cell_item_orientation(position)
		cell.structure = gridmap.get_cell_item(position)
		result.structures.append(cell)
	return result


func save_city(quiet: bool = false) -> Error:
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
	var loaded: DataMap = SaveStore.read_file(save_path, structures)
	var recovered: bool = false
	if loaded == null:
		loaded = SaveStore.read_file(save_path + ".bak", structures)
		recovered = loaded != null
	if loaded == null:
		notice.emit("Chưa có bản lưu hợp lệ. Thành phố hiện tại được giữ lại.")
		return false
	_apply_map(loaded)
	notice.emit("Đã khôi phục bản dự phòng." if recovered else "Đã mở thành phố.")
	return true


func load_sample() -> void:
	# Only load the trusted sample bundled with the project, never user resources.
	var source := load("res://sample map/map.res") as DataMap
	if source == null:
		notice.emit("Không mở được thành phố mẫu.")
		return
	var loaded := source.duplicate(true) as DataMap
	# Showcase is free exploration, with no campaign rewards or dialogue.
	for objective: Dictionary in CityScenario.CAMPAIGN.objectives:
		loaded.completed_objectives.append(str(objective.id))
	for story: Dictionary in CityScenario.CAMPAIGN.stories:
		loaded.seen_stories.append(str(story.id))
	for cell: DataStructure in loaded.structures:
		if cell.structure < 0 or cell.structure >= structures.size() or not BuildRules.contains(cell.position):
			notice.emit("Bản đồ mẫu không phù hợp với khu đất.")
			return
	_apply_map(loaded)
	_mark_dirty()
	notice.emit("Đã mở thành phố mẫu.")


func new_city() -> void:
	_apply_map(DataMap.new())
	for x: int in range(-1, 2):
		gridmap.set_cell_item(Vector3i(x, 0, 0), 0)
	_rebuild_economy()
	_mark_dirty()
	changed.emit()


func _apply_map(loaded: DataMap) -> void:
	gridmap.clear()
	map = loaded
	for cell: DataStructure in loaded.structures:
		gridmap.set_cell_item(Vector3i(cell.position.x, 0, cell.position.y), cell.structure, cell.orientation)
	_dirty = false
	_save_debounce.stop()
	_elapsed = 0.0
	has_selection = false
	feedback.clear_effects()
	_rebuild_economy()
	set_mode(Mode.VIEW)
	changed.emit()


func _update_preview() -> void:
	for child: Node in selector_container.get_children():
		selector_container.remove_child(child)
		child.queue_free()
	var model := structures[index].model.instantiate() as Node3D
	selector_container.add_child(model)
	model.position.y = 0.05
	_update_selector()


func _update_selector() -> void:
	selector.visible = mode != Mode.VIEW and has_selection
	selector_container.visible = mode == Mode.BUILD
	var sprite := selector.get_node("Sprite") as Sprite3D
	sprite.modulate = Color(0.4, 1.0, 0.7) if selection_error().is_empty() else Color(1.0, 0.35, 0.3)
	if feedback != null:
		feedback.show_coverage(Vector2i(selected_cell.x, selected_cell.z), economy.connected_home_cells, mode == Mode.BUILD and has_selection and structures[index].kind == CityEconomy.PARK)


func _get_mesh(scene: PackedScene) -> Mesh:
	return CityMeshBaker.bake(scene)


func _autosave() -> void:
	if _dirty:
		save_city(true)


func _mark_dirty() -> void:
	_dirty = true
	_save_debounce.start()


func _rebuild_economy() -> void:
	var state: DataMap = snapshot()
	economy.rebuild(state, structures)
	life.rebuild(state, economy)
	CityScenario.validate_stability(map, economy)
	if map.population <= economy.target_population:
		map.shortage_seconds = 0


func _advance_progress(settled: bool) -> void:
	var reward: int = CityScenario.advance(map, economy, settled)
	if reward > 0:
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
	if mode != Mode.BUILD:
		return ""
	var structure: Structure = structures[index]
	if not has_selection:
		return ""
	if structure.kind == CityEconomy.PARK:
		var served: int = 0
		for home: Vector2i in economy.connected_home_cells:
			if CityEconomy.park_covers(Vector2i(selected_cell.x, selected_cell.z), home):
				served += 1
		return "Phục vụ %d nhà trong 3 ô · Vùng xanh là phạm vi tác dụng" % served
	if structure.kind in [CityEconomy.HOUSING, CityEconomy.POWER, CityEconomy.WATER, CityEconomy.COMMERCE]:
		if not economy._next_to_road(Vector2i(selected_cell.x, selected_cell.z)):
			return "Vị trí này chưa cạnh đường vào · Công trình chưa hoạt động khi xây"
		if structure.kind in [CityEconomy.POWER, CityEconomy.WATER]:
			return "Công suất %d người · Vận hành $%d mỗi kỳ" % [structure.capacity, structure.upkeep]
		if structure.kind == CityEconomy.COMMERCE:
			return "Doanh thu tối đa $%d/kỳ · Phụ thuộc nhu cầu cư dân" % structure.income
		return "Sức chứa %d người · Vận hành $%d mỗi kỳ" % [structure.capacity, structure.upkeep]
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
	return "Hoàn lại 50%% giá xây · Chi phí vận hành sau bán $%d/kỳ" % projected.upkeep


func describe_selected() -> String:
	var item: int = gridmap.get_cell_item(selected_cell)
	if item == -1:
		return ""
	var structure: Structure = structures[item]
	var status: String = "Đã nối đường" if economy._next_to_road(Vector2i(selected_cell.x, selected_cell.z)) else "Chưa nối đường vào"
	if structure.kind == CityEconomy.ROAD:
		status = "Đường đã nối" if economy.connected_roads.has(Vector2i(selected_cell.x, selected_cell.z)) else "Đoạn đường chưa nối vào thành phố"
	elif structure.kind == CityEconomy.HOUSING and status == "Đã nối đường":
		status = economy.need(map)
	elif structure.kind == CityEconomy.COMMERCE:
		return "%s · Toàn thành phố có $%d nhu cầu/$%d năng lực bán hàng mỗi kỳ" % [status, economy.commercial_revenue(map.population), economy.commercial_income]
	return "%s · Công suất/sức chứa %d · Chi phí $%d/10 giây" % [status, structure.capacity, structure.upkeep]


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_node_ready():
			_autosave()
