extends CanvasLayer
## World-first HUD: task guidance, grouped building choices, explicit confirmation.

signal structure_selected(index: int)
signal action_requested(action: String)
signal scenic_changed(enabled: bool)
signal service_layer_changed(layer: String)
signal confirmation_changed(enabled: bool)

const PREVIEW = preload("res://scripts/structure_preview.gd")
const NAMES: Dictionary = {
	"road-straight": "Đường thẳng", "road-straight-lightposts": "Đường có đèn",
	"road-corner": "Đường góc", "road-split": "Ngã ba", "road-intersection": "Ngã tư",
	"pavement": "Quảng trường", "pavement-fountain": "Đài phun nước",
	"building-small-a": "Nhà phố A", "building-small-b": "Nhà phố B",
	"building-small-c": "Nhà phố C", "building-small-d": "Nhà phố D",
	"building-garage": "Cửa hàng", "grass": "Thảm cỏ",
	"grass-trees": "Vườn cây", "grass-trees-tall": "Cây cao",
	"service-power": "Trạm điện", "service-water": "Trạm nước",
}
const CATEGORIES: Array[String] = ["Đường sá", "Nhà ở", "Kinh tế", "Dịch vụ", "Cảnh quan"]
const CATEGORY_ICONS: Array[String] = ["road", "home", "shop", "services", "park"]

var _root: Control
var _safe: Control
var _cash: Label
var _population: Label
var _happiness: Label
var _income: Label
var _mission: Label
var _mission_status: Label
var _mission_caption: Label
var _mission_progress: ProgressBar
var _selection: Label
var _hint: Label
var _confirm: Button
var _rotate: Button
var _cancel: Button
var _move: Button
var _draw_road: Button
var _overlay: PanelContainer
var _resume: Button
var _continue: Button
var _new: Button
var _menu_save: HBoxContainer
var _toast: PanelContainer
var _toast_label: Label
var _toast_timer: Timer
var _context: PanelContainer
var _catalog_panel: PanelContainer
var _catalog_title: Label
var _catalog_row: HBoxContainer
var _catalog_scroll: ScrollContainer
var _collapse: Button
var _dialog: ConfirmationDialog
var _pending_action: String = ""
var _catalog: Array[Structure] = []
var _buttons: Array[Button] = []
var _previews: Array[TextureRect] = []
var _category_buttons: Array[Button] = []
var _lock_labels: Array[Label] = []
var _active_category: int = 0
var _catalog_open: bool = false
var _mode: int = 0
var _mission_line: Label
var _budget_status: Label
var _story_overlay: PanelContainer
var _story_card: PanelContainer
var _story_caption: Label
var _story_title: Label
var _story_speaker: Label
var _story_body: Label
var _story_button: Button
var _story_icon: TextureRect
var _story_id: String = ""
var _motion_toggle: CheckButton
var _sound_toggle: CheckButton
var _mission_category: int = 0
var _mission_button: Button
var _mission_rows: VBoxContainer
var _menu_card: PanelContainer
var _dock_panel: PanelContainer
var _metrics_panel: PanelContainer
var _service_status: Label
var _menu_subtitle: Label
var _scenic_exit: Button
var _scenic: bool = false
var selected_play_mode: String = "campaign"
var _creative: bool = false
var _play_mode_buttons: Dictionary[String, Button] = {}
var _slot_available: Dictionary = {}
var _slot_status: Label
var _menu_caption: Label
var _demolish: Button
var _upgrade: Button
var _land: Button
var _service_panel: PanelContainer
var _service_summary: Label
var _service_layer: String = ""
var _service_buttons: Dictionary[String, Button] = {}
var _project_panel: PanelContainer
var _project_status: Label
var _project_action: Button
var _project_note: Label
var _growth_panel: CityGrowthPanel


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = HUDTheme.make()
	add_child(_root)
	_safe = Control.new()
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_safe)
	_build_header()
	_build_bottom()
	_build_mission()
	_build_camera()
	_build_service_panel()
	_build_project_panel()
	_growth_panel = CityGrowthPanel.new()
	_growth_panel.names = NAMES
	_growth_panel.choice_requested.connect(func(kind: String) -> void: action_requested.emit("growth_" + kind))
	_safe.add_child(_growth_panel)
	_scenic_exit = HUDTheme.button("Hiện giao diện", "menu")
	_scenic_exit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_scenic_exit.offset_left = -220
	_scenic_exit.offset_top = -84
	_scenic_exit.pressed.connect(set_scenic.bind(false))
	_safe.add_child(_scenic_exit)
	_scenic_exit.hide()
	_build_menu()
	_build_story()
	_toast = PanelContainer.new()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -280
	_toast.offset_right = 280
	_toast.offset_top = 100
	_toast_label = HUDTheme.label("", 20)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_child(_toast_label)
	_root.add_child(_toast)
	_toast.hide()
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(_toast.hide)
	add_child(_toast_timer)
	_dialog = ConfirmationDialog.new()
	_dialog.theme = _root.theme
	_dialog.title = "Xác nhận"
	_dialog.dialog_autowrap = true
	# Keep the captured action until our confirmed handler closes the window.
	_dialog.dialog_hide_on_ok = false
	_dialog.get_ok_button().text = "Đồng ý"
	_dialog.get_ok_button().theme_type_variation = "PrimaryButton"
	_dialog.get_cancel_button().text = "Quay lại"
	for button: Button in [_dialog.get_ok_button(), _dialog.get_cancel_button()]:
		button.custom_minimum_size = Vector2(140, 84)
	_dialog.confirmed.connect(func() -> void:
		var action: String = _pending_action
		_dialog.hide()
		if not action.is_empty():
			action_requested.emit(action)
	)
	_dialog.visibility_changed.connect(func() -> void:
		if not _dialog.visible:
			_pending_action = ""
		confirmation_changed.emit(_dialog.visible)
	)
	add_child(_dialog)
	get_viewport().size_changed.connect(_layout_safe_area)
	_layout_safe_area()


func initialize(catalog: Array[Structure]) -> void:
	_catalog = catalog
	for i: int in range(catalog.size()):
		if catalog[i].resource_path.get_file().get_basename() == "road-straight":
			_draw_road.text = "Kéo đường · $%d/ô" % catalog[i].price
		var button: Button = HUDTheme.button("", "", "CardButton")
		button.custom_minimum_size = Vector2(154, 132)
		button.toggle_mode = true
		button.tooltip_text = "%s · $%d" % [structure_name(i), catalog[i].price]
		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 10
		content.offset_right = -10
		content.offset_top = 8
		content.offset_bottom = -8
		content.add_theme_constant_override("separation", 2)
		button.add_child(content)
		var preview := PREVIEW.new()
		preview.custom_minimum_size = Vector2(110, 62)
		content.add_child(preview)
		var name_label: Label = HUDTheme.label(structure_name(i), 18)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(name_label)
		var price: Label = HUDTheme.label("$" + _number(catalog[i].price), 16, HUDTheme.MUTED)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(price)
		_lock_labels.append(price)
		button.pressed.connect(_choose_structure.bind(i))
		_catalog_row.add_child(button)
		_previews.append(preview)
		_buttons.append(button)
	_filter_catalog()


func structure_name(index: int) -> String:
	return str(NAMES.get(_catalog[index].resource_path.get_file().get_basename(), "Công trình"))


func update_city(cash: int, index: int, mode: int, reason: String, inspecting: bool = false, creative: bool = false) -> void:
	if mode != 0 or inspecting:
		set_growth_visible(false)
	if _scenic and mode != 0:
		set_scenic(false)
	_creative = creative
	_cash.text = "Miễn phí" if creative else "$" + _number(cash)
	_mode = mode
	if mode != 0:
		set_service_layer("")
		set_project_visible(false)
		if mode in [1, 3]:
			_active_category = _category_for(_catalog[index].kind)
		close_catalog()
	for i: int in range(_buttons.size()):
		_buttons[i].set_pressed_no_signal(mode == 1 and index == i)
	_context.visible = mode != 0 or inspecting
	_rotate.visible = mode in [1, 3, 4]
	_rotate.text = "Đổi góc" if mode == 3 else "Xoay"
	_move.visible = inspecting
	if not inspecting:
		_upgrade.hide()
	_confirm.visible = mode != 0
	_cancel.text = "Hủy" if mode != 0 else "Đóng"
	_confirm.theme_type_variation = "DangerButton" if mode == 2 else "PrimaryButton"
	_confirm.disabled = not reason.is_empty()
	_confirm.text = "Xây · $%s" % _number(_catalog[index].price) if mode == 1 else "Chọn để bán"
	if creative and mode == 1:
		_confirm.text = "Xây miễn phí"
	_selection.text = "Bán công trình" if mode == 2 else structure_name(index)
	if creative and mode == 2:
		_selection.text = "Dỡ bỏ công trình"
	_hint.text = reason if not reason.is_empty() else ("Sẵn sàng xây · xác nhận để đặt công trình" if mode == 1 else "Hoàn lại 50% giá xây dựng")
	_hint.add_theme_color_override("font_color", HUDTheme.RED if not reason.is_empty() and not reason.begins_with("Chạm") and not reason.begins_with("Chọn") else HUDTheme.MUTED)
	if creative and mode == 2 and reason.is_empty():
		_hint.text = "Dỡ bỏ miễn phí"
	if mode == 4:
		_selection.text = "Di chuyển " + structure_name(index)
		_confirm.text = "Chuyển · $0"
		_hint.text = reason if not reason.is_empty() else "Miễn phí · Xác nhận để chuyển, hủy để giữ chỗ cũ"
	_update_categories()


func update_metrics(map: DataMap, economy: CityEconomy) -> void:
	var plot_size: int = CityDevelopment.plot_size(map.plot_tier)
	_land.text = "Đất\n%d×%d" % [plot_size, plot_size]
	_population.text = "%s / %s" % [_number(map.population), _number(economy.housing_capacity)]
	_happiness.text = "%d%%" % economy.happiness
	var cost := economy.operating_cost(map)
	var net: int = economy.revenue(map.population) - cost
	_income.text = ("+$" if net >= 0 else "−$") + _number(absi(net))
	if map.is_creative():
		_income.text = "$0"
	_income.add_theme_color_override("font_color", HUDTheme.GREEN if net >= 0 else HUDTheme.RED)
	if map.is_creative():
		_income.add_theme_color_override("font_color", HUDTheme.GREEN)
	var guidance: Dictionary = CityScenario.guidance(map, economy)
	_mission_caption.text = str(guidance.caption) + (" · GỢI Ý" if not CityScenario.current(map).is_empty() else "")
	_mission.text = guidance.title
	_mission_line.text = guidance.line
	_mission_category = int(guidance.category)
	_mission_status.text = guidance.status
	_mission_progress.value = float(guidance.progress)
	_mission_progress.visible = not map.is_creative()
	_mission_button.tooltip_text = "Xem nhu cầu dịch vụ" if map.is_creative() else "Xem gợi ý xây cho mục tiêu"
	_budget_status.text = "Thu $%d · Chi $%d · Kỳ sau %ds" % [economy.revenue(map.population), cost, 10 - map.cycle_seconds]
	var reserve := economy.recovery_reserve(map)
	if reserve > 0:
		_budget_status.text = "Chi $%d · Giữ $%d để khôi phục dịch vụ" % [cost, reserve]
	if map.is_creative():
		_budget_status.text = "Xây và dỡ bỏ miễn phí · Mở toàn bộ công trình"
	_demolish.text = "Dỡ bỏ" if map.is_creative() else "Bán"
	for structure: Structure in _catalog:
		if structure.resource_path.get_file().get_basename() == "road-straight":
			_draw_road.text = "Kéo đường miễn phí" if map.is_creative() else "Kéo đường · $%d/ô" % structure.price
	_service_status.text = "Điện: %d · Nước: %d · Chỗ ở: %d\nCông viên đang phục vụ %d/%d nhà" % [economy.power, economy.water, economy.housing_capacity, economy.homes_with_park, economy.connected_houses]
	_size_mission()
	for i: int in range(_lock_labels.size()):
		var locked: bool = not map.is_creative() and map.peak_population < _catalog[i].unlock_population
		_lock_labels[i].text = "Miễn phí" if map.is_creative() else ("Mở từ %d dân" % _catalog[i].unlock_population if locked else "$" + _number(_catalog[i].price))
		_lock_labels[i].add_theme_color_override("font_color", HUDTheme.MUTED if locked else HUDTheme.GREEN)
		_buttons[i].tooltip_text = structure_name(i) + (" · Miễn phí" if map.is_creative() else " · $%d" % _catalog[i].price)


func show_inspection(index: int, description: String, upgrade: Dictionary = {}) -> void:
	close_catalog()
	_metrics_panel.hide()
	_context.show()
	_selection.text = structure_name(index)
	_hint.text = description
	_hint.add_theme_color_override("font_color", HUDTheme.MUTED)
	_cancel.text = "Đóng"
	_move.show()
	_upgrade.visible = _catalog[index].kind == CityEconomy.HOUSING
	_upgrade.disabled = int(upgrade.get("target", -1)) < 0
	_upgrade.text = "Đã tối đa" if _upgrade.disabled else "Nâng cấp"
	_upgrade.tooltip_text = str(upgrade.get("error", "Xem sức chứa và giá trước khi nâng cấp"))
	_sync_toolbar()


func show_upgrade_preview(plan: Dictionary, reason: String) -> void:
	_selection.text = "Nâng cấp nhà"
	if int(plan.source) >= 0 and int(plan.target) >= 0:
		_selection.text = structure_name(int(plan.source)) + " → " + structure_name(int(plan.target))
	_confirm.text = "Nâng miễn phí" if _creative else "Nâng · $" + _number(int(plan.cost))
	var running_cost: String = "Miễn phí vận hành" if _creative else "Vận hành $%d → $%d/kỳ" % [plan.old_upkeep, plan.new_upkeep]
	var services: String = "Dịch vụ hiện đáp ứng %d/%d chỗ ở sau nâng cấp" % [plan.served_capacity, plan.housing_capacity]
	if not bool(plan.connected):
		services = "Vị trí chưa nối đường vào · Nâng cấp chưa đón thêm cư dân"
	_hint.text = reason if not reason.is_empty() else "Sức chứa %d → %d · %s\n%s" % [plan.old_capacity, plan.new_capacity, running_cost, services]
	_confirm.disabled = not reason.is_empty()


func show_expansion_preview(plan: Dictionary, reason: String) -> void:
	_selection.text = "%d×%d → %d×%d · Thêm %d ô" % [plan.old_size, plan.old_size, plan.new_size, plan.new_size, plan.added_cells]
	_confirm.text = "Mở miễn phí" if _creative else "Mở · $" + _number(int(plan.cost))
	if int(plan.added_cells) == 0:
		_selection.text = "Khu đất %d × %d" % [plan.old_size, plan.old_size]
		_confirm.text = "Đã mở hết"
		_cancel.text = "Đóng"
	_hint.text = reason if not reason.is_empty() else "Vùng vàng là đất sẽ mở · Bố cục thành phố được giữ nguyên"
	_hint.add_theme_color_override("font_color", HUDTheme.MUTED if int(plan.added_cells) == 0 or reason.is_empty() else HUDTheme.RED)
	_confirm.disabled = not reason.is_empty()


func show_road_preview(plan: Dictionary, reason: String) -> void:
	_selection.text = "Kéo đường · %d ô mới" % plan.new_cells.size()
	_confirm.text = "Xây · $%s" % _number(int(plan.cost))
	if _creative:
		_confirm.text = "Xây miễn phí"
	_hint.text = reason if not reason.is_empty() else "Xác nhận cả tuyến · Đường có sẵn không tính tiền"
	_confirm.disabled = not reason.is_empty()


func show_sale_preview(index: int) -> void:
	_selection.text = ("Dỡ bỏ " if _creative else "Bán ") + structure_name(index)
	_confirm.text = "Dỡ bỏ" if _creative else "Bán · +$" + _number(BuildRules.refund(_catalog[index].price))


func show_menu(in_game: bool, active_mode: String, available: Dictionary) -> void:
	set_project_visible(false)
	set_service_layer("")
	set_scenic(false)
	_metrics_panel.hide()
	_overlay.show()
	_menu_caption.text = "ĐANG CHƠI · " + str(CitySlots.NAMES[active_mode]).to_upper() if in_game else "CHỌN CÁCH CHƠI"
	_slot_available = available
	_menu_save.visible = in_game
	_sync_play_mode()


func select_play_mode(play_mode: String) -> void:
	if not CitySlots.MODES.has(play_mode):
		return
	selected_play_mode = play_mode
	if not _play_mode_buttons.is_empty():
		_sync_play_mode()


func _sync_play_mode() -> void:
	for mode: String in _play_mode_buttons:
		_play_mode_buttons[mode].set_pressed_no_signal(mode == selected_play_mode)
	var available: bool = bool(_slot_available.get(selected_play_mode, false))
	_new.text = "Tạo chiến dịch" if selected_play_mode == "campaign" else ("Tạo khu tự do" if selected_play_mode == "sandbox" else "Tạo từ bản mẫu")
	_new.theme_type_variation = "Button" if available else "PrimaryButton"
	_continue.theme_type_variation = "PrimaryButton" if available else "Button"
	_continue.disabled = not available
	_slot_status.text = "Đã có bản lưu riêng · Mở để tiếp tục" if available else "Chưa có bản lưu · Tạo để bắt đầu"
	match selected_play_mode:
		"campaign": _menu_subtitle.text = "Chơi theo 3 chương. Quản lý tiền và dịch vụ để phát triển thành phố."
		"sandbox": _menu_subtitle.text = "Xây miễn phí, mở mọi công trình. Nhà vẫn cần đường, điện và nước."
		"showcase": _menu_subtitle.text = "Bố cục có sẵn để khám phá và sửa miễn phí. Có bản lưu riêng."


func hide_menu() -> void:
	_overlay.hide()


func show_notice(message: String) -> void:
	_toast_label.text = message
	_toast.show()
	_toast_timer.start(3.0)


func confirm_action(action: String, message: String) -> void:
	set_growth_visible(false)
	_pending_action = action
	_dialog.dialog_text = message
	_dialog.popup_centered(Vector2i(550, 250))


func cancel_confirmation() -> void:
	_pending_action = ""
	_dialog.hide()


func open_category(category: int) -> void:
	set_project_visible(false)
	set_service_layer("")
	set_scenic(false)
	_metrics_panel.hide()
	_active_category = clampi(category, 0, CATEGORIES.size() - 1)
	_catalog_open = true
	_catalog_panel.show()
	_collapse.show()
	_filter_catalog()
	action_requested.emit("cancel")
	_update_categories()


func close_catalog() -> void:
	_catalog_open = false
	_catalog_panel.hide()
	_collapse.hide()
	_update_categories()


func _choose_structure(index: int) -> void:
	# Close the browser after choosing; keep only the contextual action bar.
	close_catalog()
	_active_category = _category_for(_catalog[index].kind)
	structure_selected.emit(index)
	Audio.play("sounds/toggle.ogg", -28)


func _filter_catalog() -> void:
	var count: int = 0
	for i: int in range(_buttons.size()):
		_buttons[i].visible = _category_for(_catalog[i].kind) == _active_category
		if _buttons[i].visible:
			count += 1
			if _catalog_open and _previews[i].texture == null:
				_previews[i].setup(_catalog[i].model)
	_catalog_title.text = "%s  ·  %d công trình" % [CATEGORIES[_active_category], count]
	_draw_road.visible = _active_category == 0
	_catalog_scroll.scroll_horizontal = 0


func _update_categories() -> void:
	for i: int in range(_category_buttons.size()):
		_category_buttons[i].set_pressed_no_signal(i == _active_category and (_catalog_open or _mode == 1))
	_sync_toolbar()


func _size_mission() -> void:
	if _mission_rows == null:
		return
	_mission_button.custom_minimum_size.y = 132
	_mission_button.size.y = 132
	_mission_button.visible = _mode == 0 and not _catalog_open and not _scenic and not _metrics_panel.visible and not _context.visible and _service_layer.is_empty() and not _project_panel.visible and (_growth_panel == null or not _growth_panel.visible)


func _sync_toolbar() -> void:
	if _dock_panel != null:
		_dock_panel.visible = not _catalog_open and not _context.visible and (_growth_panel == null or not _growth_panel.visible)
	_size_mission()


func _toggle_details() -> void:
	set_growth_visible(false)
	set_project_visible(false)
	set_service_layer("")
	_metrics_panel.visible = not _metrics_panel.visible
	_size_mission()


func _hide_details() -> void:
	_metrics_panel.hide()
	_size_mission()


func set_scenic(enabled: bool) -> void:
	set_growth_visible(false)
	set_project_visible(false)
	set_service_layer("")
	_scenic = enabled
	for name: String in ["Top", "Bottom", "CameraControls"]:
		_safe.get_node(name).visible = not enabled
	_scenic_exit.visible = enabled
	_metrics_panel.hide()
	_toast.hide()
	_size_mission()
	scenic_changed.emit(enabled)


func _toggle_catalog() -> void:
	if _catalog_open:
		close_catalog()
	else:
		open_category(_active_category)


func _category_for(kind: int) -> int:
	match kind:
		1: return 0
		2: return 1
		3: return 2
		5, 6: return 3
	return 4


func _build_header() -> void:
	var top := HBoxContainer.new()
	top.name = "Top"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_safe.add_child(top)
	var resources := HUDTheme.button("")
	resources.name = "CityStats"
	resources.custom_minimum_size = Vector2(604, 72)
	resources.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	resources.tooltip_text = "Xem thu chi, dịch vụ và gợi ý phát triển"
	resources.pressed.connect(_toggle_details)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.offset_top = 8
	row.offset_bottom = -8
	row.add_theme_constant_override("separation", 16)
	resources.add_child(row)
	_cash = _stat(row, "Ngân sách", "coins", 148)
	_population = _stat(row, "Cư dân / chỗ ở", "people", 150)
	_happiness = _stat(row, "Hài lòng", "smile", 100)
	_income = _stat(row, "Lãi / 10 giây", "income", 130)
	top.add_child(resources)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(_action_button("Menu", "menu", "menu"))
	_metrics_panel = PanelContainer.new()
	_metrics_panel.name = "CityDetails"
	_metrics_panel.position = Vector2(0, 96)
	_metrics_panel.custom_minimum_size.x = 520
	_safe.add_child(_metrics_panel)
	var details := VBoxContainer.new()
	_metrics_panel.add_child(details)
	var heading := HBoxContainer.new()
	var title: Label = HUDTheme.label("Thành phố của bạn", 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(title)
	var dismiss: Button = HUDTheme.button("", "close")
	dismiss.tooltip_text = "Đóng chi tiết"
	dismiss.custom_minimum_size.x = 84
	dismiss.pressed.connect(_hide_details)
	heading.add_child(dismiss)
	details.add_child(heading)
	_budget_status = HUDTheme.label("", 18, HUDTheme.GREEN)
	details.add_child(_budget_status)
	_service_status = HUDTheme.label("", 18)
	details.add_child(_service_status)
	_mission_line = HUDTheme.label("", 18, HUDTheme.MUTED)
	_mission_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_line.custom_minimum_size.x = 470
	details.add_child(_mission_line)
	_metrics_panel.hide()


func _stat(row: HBoxContainer, caption: String, icon_name: String, width: int) -> Label:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	column.custom_minimum_size.x = width
	column.add_child(HUDTheme.label(caption, 14, HUDTheme.MUTED))
	var values := HBoxContainer.new()
	values.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = load("res://sprites/ui/%s.svg" % icon_name) as Texture2D
	icon.modulate = HUDTheme.GREEN if icon_name != "coins" else Color("bd8d32")
	icon.custom_minimum_size = Vector2(20, 20)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	values.add_child(icon)
	var value: Label = HUDTheme.label("0", 24)
	value.clip_text = true
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	values.add_child(value)
	column.add_child(values)
	row.add_child(column)
	return value


func _build_bottom() -> void:
	var bottom := VBoxContainer.new()
	bottom.name = "Bottom"
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_safe.add_child(bottom)
	_context = _centered_panel(bottom, 960)
	_context.name = "Context"
	var actions := HBoxContainer.new()
	_context.add_child(actions)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	_selection = HUDTheme.label("", 22)
	_hint = HUDTheme.label("", 18, HUDTheme.MUTED)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = 400
	info.add_child(_selection)
	info.add_child(_hint)
	actions.add_child(info)
	_rotate = _action_button("Xoay", "rotate", "rotate")
	_move = _action_button("Di chuyển", "move")
	_move.hide()
	_upgrade = _action_button("Nâng cấp", "upgrade")
	_upgrade.hide()
	_confirm = _action_button("Xây", "confirm", "", "PrimaryButton")
	_confirm.custom_minimum_size.x = 172
	_cancel = _action_button("Hủy", "cancel", "close")
	_cancel.pressed.connect(close_catalog)
	for button: Button in [_rotate, _move, _upgrade, _confirm, _cancel]:
		actions.add_child(button)
	_context.hide()
	_catalog_panel = _centered_panel(bottom, 960)
	_catalog_panel.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 20, 12))
	var rows := VBoxContainer.new()
	_catalog_panel.add_child(rows)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	rows.add_child(tabs)
	for i: int in range(CATEGORIES.size()):
		var button: Button = HUDTheme.button(CATEGORIES[i], CATEGORY_ICONS[i], "DockButton")
		button.add_theme_font_size_override("font_size", 18)
		button.custom_minimum_size.x = 140
		button.toggle_mode = true
		button.pressed.connect(open_category.bind(i))
		tabs.add_child(button)
		_category_buttons.append(button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	_collapse = HUDTheme.button("", "close")
	_collapse.custom_minimum_size.x = 84
	_collapse.tooltip_text = "Đóng danh mục"
	_collapse.pressed.connect(close_catalog)
	tabs.add_child(_collapse)
	_catalog_title = HUDTheme.label("", 17, HUDTheme.MUTED)
	var catalog_tools := HBoxContainer.new()
	rows.add_child(catalog_tools)
	_catalog_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog_tools.add_child(_catalog_title)
	_draw_road = _action_button("Kéo đường · $25/ô", "road", "road", "PrimaryButton")
	catalog_tools.add_child(_draw_road)
	_catalog_scroll = ScrollContainer.new()
	_catalog_scroll.custom_minimum_size.y = 132
	_catalog_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(_catalog_scroll)
	_catalog_row = HBoxContainer.new()
	_catalog_scroll.add_child(_catalog_row)
	_catalog_panel.hide()
	_dock_panel = _centered_panel(bottom, 0)
	_dock_panel.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 24, 6))
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 4)
	_dock_panel.add_child(tools)
	var build_button: Button = HUDTheme.button("Xây dựng", "home", "PrimaryButton")
	build_button.custom_minimum_size.x = 170
	build_button.pressed.connect(_toggle_catalog)
	tools.add_child(build_button)
	_demolish = _action_button("Bán", "demolish", "bulldozer")
	tools.add_child(_demolish)
	tools.add_child(_action_button("Dịch vụ", "services", "services"))
	tools.add_child(_action_button("Khu phố", "neighborhood", "park"))
	var scenic_button: Button = HUDTheme.button("Ngắm phố", "city")
	scenic_button.custom_minimum_size.x = 172
	scenic_button.pressed.connect(set_scenic.bind(true))
	tools.add_child(scenic_button)


func _centered_panel(parent: VBoxContainer, width: int) -> PanelContainer:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	return panel


func _build_mission() -> void:
	var mission_button: Button = HUDTheme.button("")
	_mission_button = mission_button
	mission_button.name = "Mission"
	mission_button.position = Vector2(0, 100)
	mission_button.custom_minimum_size = Vector2(310, 132)
	mission_button.tooltip_text = "Chạm để xem vị trí và công trình gợi ý"
	for state: String in ["normal", "hover", "pressed"]:
		mission_button.add_theme_stylebox_override(state, HUDTheme.panel())
	mission_button.pressed.connect(func() -> void: action_requested.emit("mission"))
	_safe.add_child(mission_button)
	var rows := VBoxContainer.new()
	_mission_rows = rows
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rows.offset_left = 14
	rows.offset_right = -14
	rows.offset_top = 10
	rows.offset_bottom = -10
	rows.add_theme_constant_override("separation", 3)
	mission_button.add_child(rows)
	_mission_caption = HUDTheme.label("MỤC TIÊU", 13, HUDTheme.MUTED)
	_mission_caption.clip_text = true
	_mission = HUDTheme.label("", 20)
	_mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission.max_lines_visible = 2
	_mission.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mission_status = HUDTheme.label("", 15, HUDTheme.MUTED)
	_mission_status.clip_text = true
	_mission_progress = ProgressBar.new()
	_mission_progress.max_value = 1.0
	_mission_progress.show_percentage = false
	_mission_progress.custom_minimum_size.y = 4
	_mission_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Control in [_mission_caption, _mission, _mission_status, _mission_progress]:
		rows.add_child(child)


func _build_camera() -> void:
	var column := VBoxContainer.new()
	column.name = "CameraControls"
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	column.offset_left = -84
	column.offset_right = 0
	column.offset_top = 100
	column.offset_bottom = 372
	_safe.add_child(column)
	var rotate: Button = _action_button("", "camera_rotate", "rotate")
	rotate.custom_minimum_size.x = 84
	rotate.tooltip_text = "Xoay góc nhìn"
	column.add_child(rotate)
	var center: Button = _action_button("", "camera_center", "center")
	center.custom_minimum_size.x = 84
	center.tooltip_text = "Xem toàn thành phố"
	column.add_child(center)
	_land = _action_button("Đất", "land")
	_land.custom_minimum_size.x = 84
	_land.add_theme_font_size_override("font_size", 18)
	_land.tooltip_text = "Xem khu đất và điều kiện mở rộng"
	column.add_child(_land)


func _build_service_panel() -> void:
	_service_panel = PanelContainer.new()
	_service_panel.position = Vector2(0, 100)
	_service_panel.custom_minimum_size.x = 490
	_safe.add_child(_service_panel)
	var rows := VBoxContainer.new()
	_service_panel.add_child(rows)
	var heading := HBoxContainer.new()
	var title: Label = HUDTheme.label("Bản đồ dịch vụ", 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(title)
	var dismiss: Button = _action_button("", "service_close", "close")
	dismiss.custom_minimum_size.x = 84
	dismiss.tooltip_text = "Đóng bản đồ dịch vụ"
	heading.add_child(dismiss)
	rows.add_child(heading)
	var tabs := HBoxContainer.new()
	for layer: String in CityServiceView.LAYERS:
		var button: Button = _action_button(str(CityServiceView.NAMES[layer]), "service_" + layer)
		button.toggle_mode = true
		button.custom_minimum_size.x = 100
		_service_buttons[layer] = button
		tabs.add_child(button)
	rows.add_child(tabs)
	_service_summary = HUDTheme.label("", 18)
	_service_summary.custom_minimum_size.x = 450
	_service_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_service_summary)
	var legend: Label = HUDTheme.label("✓ Đáp ứng    − Cần thêm    × Chưa nối/thiếu\n+ Nguồn phục vụ · Chạm công trình để xem chi tiết", 17, HUDTheme.MUTED)
	rows.add_child(legend)
	_service_panel.hide()


func set_service_layer(layer: String) -> void:
	set_growth_visible(false)
	var changed: bool = layer != _service_layer
	_service_layer = layer
	if _service_panel == null:
		return
	_service_panel.visible = not layer.is_empty()
	for id: String in _service_buttons:
		_service_buttons[id].set_pressed_no_signal(id == layer)
	if not layer.is_empty():
		set_project_visible(false)
		_metrics_panel.hide()
		close_catalog()
	_size_mission()
	if changed:
		service_layer_changed.emit(layer)


func _build_project_panel() -> void:
	_project_panel = PanelContainer.new()
	_project_panel.position = Vector2(0, 100)
	_project_panel.custom_minimum_size.x = 490
	_safe.add_child(_project_panel)
	var rows := VBoxContainer.new()
	_project_panel.add_child(rows)
	var heading := HBoxContainer.new()
	var title: Label = HUDTheme.label("Góc sinh hoạt chung", 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(title)
	var dismiss: Button = _action_button("", "project_close", "close")
	dismiss.custom_minimum_size.x = 84
	heading.add_child(dismiss)
	rows.add_child(heading)
	var description: Label = HUDTheme.label("DỰ ÁN TÙY CHỌN\nĐặt đài phun nước cạnh đường nối, trong 3 ô theo cạnh lưới quanh ít nhất 3 nhà.", 18)
	description.custom_minimum_size.x = 450
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(description)
	_project_status = HUDTheme.label("", 20, HUDTheme.GREEN)
	_project_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_project_status.custom_minimum_size.x = 450
	rows.add_child(_project_status)
	_project_note = HUDTheme.label("", 17, HUDTheme.MUTED)
	_project_note.custom_minimum_size.x = 450
	_project_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_project_note)
	_project_action = _action_button("Chọn vị trí", "project_place", "park", "PrimaryButton")
	rows.add_child(_project_action)
	_project_panel.hide()


func set_project_visible(enabled: bool) -> void:
	if enabled:
		set_growth_visible(false)
	if _project_panel == null:
		return
	_project_panel.visible = enabled
	if enabled:
		set_service_layer("")
		_metrics_panel.hide()
		close_catalog()
	_size_mission()


func update_neighborhood(project: Dictionary) -> void:
	_project_action.disabled = not bool(project.unlocked)
	_project_action.text = "Xem góc sinh hoạt" if bool(project.complete) else "Chọn vị trí"
	_project_status.text = "%d/%d nhà được phục vụ" % [project.homes, project.required]
	if not bool(project.unlocked):
		_project_status.text = "Mở khi từng đạt 50 cư dân"
	elif bool(project.complete):
		_project_status.text = "Đã có góc sinh hoạt · %d nhà gần đài phun nước" % project.homes
	var price: String = "Xây/vận hành miễn phí" if bool(project.creative) else "Xây $%d · Vận hành $%d/kỳ" % [project.price, project.upkeep]
	_project_note.text = price + "\nTăng vùng công viên cho nhà gần đó. Cư dân tụ họp khi có người ở và hạ tầng hoạt động."
	if bool(project.complete):
		_project_note.text = "Bố cục hiện tại đã đạt. Di chuyển hoặc dỡ công trình sẽ tính lại.\n" + ("Đang có sinh hoạt minh họa." if bool(project.active) else "Chờ cư dân và hạ tầng để có sinh hoạt minh họa.")


func show_growth(options: Array[Dictionary]) -> void:
	set_scenic(false)
	close_catalog()
	_growth_panel.update_options(options)
	_growth_panel.show()
	_sync_toolbar()


func set_growth_visible(enabled: bool) -> void:
	if _growth_panel == null:
		return
	_growth_panel.visible = enabled
	_sync_toolbar()


func _build_menu() -> void:
	_overlay = PanelContainer.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_theme_stylebox_override("panel", HUDTheme.panel(Color(0.06, 0.15, 0.11, 0.75), 0, 24, false))
	_root.add_child(_overlay)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	var card := PanelContainer.new()
	_menu_card = card
	card.custom_minimum_size.x = 620
	card.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 24, 20))
	center.add_child(card)
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 8)
	card.add_child(copy)
	_menu_caption = HUDTheme.label("CHỌN CÁCH CHƠI", 13, HUDTheme.GREEN)
	copy.add_child(_menu_caption)
	copy.add_child(HUDTheme.label("Từ con đường nhỏ", 32))
	var modes := HBoxContainer.new()
	copy.add_child(modes)
	for mode: String in CitySlots.MODES:
		var button: Button = HUDTheme.button(str(CitySlots.NAMES[mode]), "", "DockButton")
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.x = 180
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(select_play_mode.bind(mode))
		modes.add_child(button)
		_play_mode_buttons[mode] = button
	_menu_subtitle = HUDTheme.label("", 17, HUDTheme.MUTED)
	_menu_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_subtitle.custom_minimum_size = Vector2(560, 50)
	copy.add_child(_menu_subtitle)
	_slot_status = HUDTheme.label("", 16, HUDTheme.MUTED)
	copy.add_child(_slot_status)
	var start_actions := HBoxContainer.new()
	copy.add_child(start_actions)
	_new = HUDTheme.button("Tạo chiến dịch", "home", "PrimaryButton")
	_new.pressed.connect(func() -> void: action_requested.emit("new_" + selected_play_mode))
	_continue = HUDTheme.button("Mở bản lưu", "city")
	_continue.pressed.connect(func() -> void: action_requested.emit("open_" + selected_play_mode))
	for button: Button in [_new, _continue]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		start_actions.add_child(button)
	_menu_save = HBoxContainer.new()
	_resume = _action_button("Tiếp tục hiện tại", "resume", "arrow", "PrimaryButton")
	var save_current: Button = _action_button("Lưu hiện tại", "save")
	for button: Button in [_resume, save_current]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_menu_save.add_child(button)
	copy.add_child(_menu_save)
	_motion_toggle = CheckButton.new()
	_motion_toggle.text = "Giảm chuyển động"
	_motion_toggle.custom_minimum_size.y = 64
	_motion_toggle.toggled.connect(func(_enabled: bool) -> void: action_requested.emit("toggle_motion"))
	copy.add_child(_motion_toggle)
	_sound_toggle = CheckButton.new()
	_sound_toggle.text = "Âm thanh"
	_sound_toggle.custom_minimum_size.y = 64
	_sound_toggle.button_pressed = true
	_sound_toggle.toggled.connect(func(_enabled: bool) -> void: action_requested.emit("toggle_sound"))
	copy.add_child(_sound_toggle)


func set_placement_advice(message: String) -> void:
	if not message.is_empty():
		_hint.text = message
		_hint.add_theme_color_override("font_color", HUDTheme.MUTED)


func show_story(story: Dictionary) -> void:
	set_scenic(false)
	_metrics_panel.hide()
	_story_id = str(story.id)
	_story_caption.text = str(story.eyebrow)
	_story_title.text = str(story.title)
	_story_speaker.text = str(story.speaker)
	_story_body.text = str(story.body)
	_story_button.text = str(story.button)
	_story_icon.texture = load("res://sprites/ui/%s.svg" % str(story.icon)) as Texture2D
	close_catalog()
	_story_overlay.show()
	_toast.hide()


func hide_story() -> void:
	_story_overlay.hide()
	_story_id = ""


func _build_story() -> void:
	_story_overlay = PanelContainer.new()
	_story_overlay.name = "StoryOverlay"
	_story_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_story_overlay.add_theme_stylebox_override("panel", HUDTheme.panel(Color(0.06, 0.15, 0.11, 0.72), 0, 24, false))
	_root.add_child(_story_overlay)
	var center := CenterContainer.new()
	_story_overlay.add_child(center)
	_story_card = PanelContainer.new()
	_story_card.custom_minimum_size.x = 700
	_story_card.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 28, 28))
	center.add_child(_story_card)
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 14)
	_story_card.add_child(copy)
	var top := HBoxContainer.new()
	copy.add_child(top)
	_story_icon = TextureRect.new()
	_story_icon.custom_minimum_size = Vector2(40, 40)
	_story_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_story_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_story_icon.modulate = HUDTheme.GREEN
	top.add_child(_story_icon)
	_story_caption = HUDTheme.label("", 16, HUDTheme.GREEN)
	_story_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_story_caption)
	_story_title = HUDTheme.label("", 32)
	_story_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_title.custom_minimum_size.x = 644
	copy.add_child(_story_title)
	_story_speaker = HUDTheme.label("", 18, HUDTheme.GREEN)
	copy.add_child(_story_speaker)
	_story_body = HUDTheme.label("", 21, HUDTheme.MUTED)
	_story_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_body.custom_minimum_size.x = 644
	copy.add_child(_story_body)
	_story_button = HUDTheme.button("", "arrow", "PrimaryButton")
	_story_button.pressed.connect(func() -> void: action_requested.emit("story_continue"))
	copy.add_child(_story_button)
	copy.add_child(_action_button("Lưu và tạm dừng", "story_pause"))
	_story_overlay.hide()


func _action_button(text: String, action: String, icon_name: String = "", variation: String = "Button") -> Button:
	var button: Button = HUDTheme.button(text, icon_name, variation)
	button.pressed.connect(func() -> void: action_requested.emit(action))
	return button


func _layout_safe_area() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var minimum := Vector2(24, 16)
	var maximum: Vector2 = size - minimum
	if OS.get_name() in ["iOS", "Android"]:
		var display: Vector2 = Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if display.x > 0.0 and display.y > 0.0 and safe.has_area():
			minimum = safe.position / display * size + Vector2(16, 10)
			maximum = safe.end / display * size - Vector2(16, 10)
	_safe.position = minimum
	_safe.size = maximum - minimum


func _number(value: int) -> String:
	var result: String = str(value)
	var position: int = result.length() - 3
	while position > 0:
		result = result.insert(position, ".")
		position -= 3
	return result
