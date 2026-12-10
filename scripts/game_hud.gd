extends CanvasLayer
## World-first HUD: task guidance, grouped building choices, explicit confirmation.

signal structure_selected(index: int)
signal action_requested(action: String)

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
var _hero: TextureRect
var _dialog: ConfirmationDialog
var _pending_action: String = ""
var _catalog: Array[Structure] = []
var _buttons: Array[Button] = []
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
var _mission_category: int = 0
var _mission_button: Button
var _mission_rows: VBoxContainer
var _menu_card: PanelContainer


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
	_build_menu()
	_build_story()
	_toast = PanelContainer.new()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -280
	_toast.offset_right = 280
	_toast.offset_top = 118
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
	_dialog.get_ok_button().text = "Đồng ý"
	_dialog.get_ok_button().theme_type_variation = "PrimaryButton"
	_dialog.get_cancel_button().text = "Quay lại"
	for button: Button in [_dialog.get_ok_button(), _dialog.get_cancel_button()]:
		button.custom_minimum_size = Vector2(140, 84)
	_dialog.confirmed.connect(func() -> void: action_requested.emit(_pending_action))
	add_child(_dialog)
	get_viewport().size_changed.connect(_layout_safe_area)
	_layout_safe_area()


func initialize(catalog: Array[Structure]) -> void:
	_catalog = catalog
	for i: int in range(catalog.size()):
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
		preview.setup(catalog[i].model)
		_buttons.append(button)
	_hero.setup(catalog[7].model, catalog)
	_filter_catalog()


func structure_name(index: int) -> String:
	return str(NAMES.get(_catalog[index].resource_path.get_file().get_basename(), "Công trình"))


func update_city(cash: int, index: int, mode: int, reason: String) -> void:
	_cash.text = "$" + _number(cash)
	_mode = mode
	if mode != 0:
		if mode == 1:
			_active_category = _category_for(_catalog[index].kind)
		close_catalog()
	for i: int in range(_buttons.size()):
		_buttons[i].set_pressed_no_signal(mode == 1 and index == i)
	_context.visible = mode != 0
	_rotate.visible = mode == 1
	_confirm.visible = mode != 0
	_cancel.text = "Hủy" if mode != 0 else "Đóng"
	_confirm.theme_type_variation = "DangerButton" if mode == 2 else "PrimaryButton"
	_confirm.disabled = not reason.is_empty()
	_confirm.text = "Xây · $%s" % _number(_catalog[index].price) if mode == 1 else "Chọn để bán"
	_selection.text = "Bán công trình" if mode == 2 else structure_name(index)
	_hint.text = reason if not reason.is_empty() else ("Sẵn sàng xây · xác nhận để đặt công trình" if mode == 1 else "Hoàn lại 50% giá xây dựng")
	_hint.add_theme_color_override("font_color", HUDTheme.RED if not reason.is_empty() and not reason.begins_with("Chạm") and not reason.begins_with("Chọn") else HUDTheme.MUTED)
	_update_categories()


func update_metrics(map: DataMap, economy: CityEconomy) -> void:
	_population.text = "%s / %s" % [_number(map.population), _number(economy.housing_capacity)]
	_happiness.text = "%d%%" % economy.happiness
	var net: int = economy.revenue(map.population) - economy.upkeep
	_income.text = ("+$" if net >= 0 else "−$") + _number(absi(net))
	_income.add_theme_color_override("font_color", HUDTheme.GREEN if net >= 0 else HUDTheme.RED)
	var guidance: Dictionary = CityScenario.guidance(map, economy)
	_mission_caption.text = str(guidance.caption) + (" · GỢI Ý" if not CityScenario.current(map).is_empty() else "")
	_mission.text = guidance.title
	_mission_line.text = guidance.line
	_mission_category = int(guidance.category)
	_mission_status.text = guidance.status
	_mission_progress.value = float(guidance.progress)
	_budget_status.text = "Thu $%d · Chi $%d · Kỳ sau %ds" % [economy.revenue(map.population), economy.upkeep, 10 - map.cycle_seconds]
	_size_mission()
	for i: int in range(_lock_labels.size()):
		var locked: bool = map.peak_population < _catalog[i].unlock_population
		_lock_labels[i].text = "Mở từ %d dân" % _catalog[i].unlock_population if locked else "$" + _number(_catalog[i].price)
		_lock_labels[i].add_theme_color_override("font_color", HUDTheme.MUTED if locked else HUDTheme.GREEN)


func show_inspection(index: int, description: String) -> void:
	close_catalog()
	_context.show()
	_selection.text = structure_name(index)
	_hint.text = description
	_hint.add_theme_color_override("font_color", HUDTheme.MUTED)
	_cancel.text = "Đóng"


func show_sale_preview(index: int) -> void:
	_selection.text = "Bán " + structure_name(index)
	_confirm.text = "Bán · +$" + _number(BuildRules.refund(_catalog[index].price))


func show_menu(in_game: bool, can_continue: bool) -> void:
	_overlay.show()
	_resume.visible = in_game
	_new.theme_type_variation = "Button" if in_game else "PrimaryButton"
	_continue.visible = not in_game
	_continue.disabled = not can_continue
	_menu_save.visible = in_game


func hide_menu() -> void:
	_overlay.hide()


func show_notice(message: String) -> void:
	_toast_label.text = message
	_toast.show()
	_toast_timer.start(3.0)


func confirm_action(action: String, message: String) -> void:
	_pending_action = action
	_dialog.dialog_text = message
	_dialog.popup_centered(Vector2i(550, 250))


func open_category(category: int) -> void:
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
	_catalog_title.text = "%s  ·  %d công trình" % [CATEGORIES[_active_category], count]
	_catalog_scroll.scroll_horizontal = 0


func _update_categories() -> void:
	for i: int in range(_category_buttons.size()):
		_category_buttons[i].set_pressed_no_signal(i == _active_category and (_catalog_open or _mode == 1))
	_size_mission()


func _size_mission() -> void:
	if _mission_rows == null:
		return
	_mission_line.visible = _mode == 0 and not _catalog_open
	_mission_button.custom_minimum_size.y = 300
	_mission_button.size.y = 300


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
	var brand := PanelContainer.new()
	brand.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.GREEN))
	var brand_copy := VBoxContainer.new()
	brand_copy.add_theme_constant_override("separation", 2)
	brand_copy.add_child(HUDTheme.label("THÀNH PHỐ", 13, Color("d4e7d6")))
	brand_copy.add_child(HUDTheme.label("CỦA ANH", 21, Color.WHITE))
	brand.custom_minimum_size.x = 160
	brand.add_child(brand_copy)
	top.add_child(brand)
	var resources := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	resources.add_child(row)
	_cash = _stat(row, "Ngân sách", "coins", 174)
	_population = _stat(row, "Cư dân / chỗ ở", "people", 174)
	_happiness = _stat(row, "Hài lòng", "smile", 110)
	_income = _stat(row, "Mỗi 10 giây", "income", 146)
	top.add_child(resources)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(_action_button("Menu", "menu", "menu"))


func _stat(row: HBoxContainer, caption: String, icon_name: String, width: int) -> Label:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.custom_minimum_size.x = width
	column.add_child(HUDTheme.label(caption, 18, HUDTheme.MUTED))
	var values := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.texture = load("res://sprites/ui/%s.svg" % icon_name) as Texture2D
	icon.modulate = HUDTheme.GREEN if icon_name != "coins" else Color("bd8d32")
	icon.custom_minimum_size = Vector2(24, 24)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	values.add_child(icon)
	var value: Label = HUDTheme.label("0", 30)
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
	_context = _centered_panel(bottom, 980)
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
	_confirm = _action_button("Xây", "confirm", "", "PrimaryButton")
	_confirm.custom_minimum_size.x = 172
	_cancel = _action_button("Hủy", "cancel", "close")
	_cancel.pressed.connect(close_catalog)
	for button: Button in [_rotate, _confirm, _cancel]:
		actions.add_child(button)
	_context.hide()
	_catalog_panel = _centered_panel(bottom, 980)
	_catalog_panel.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 20, 12))
	var rows := VBoxContainer.new()
	_catalog_panel.add_child(rows)
	_catalog_title = HUDTheme.label("", 17, HUDTheme.MUTED)
	rows.add_child(_catalog_title)
	_catalog_scroll = ScrollContainer.new()
	_catalog_scroll.custom_minimum_size.y = 132
	_catalog_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(_catalog_scroll)
	_catalog_row = HBoxContainer.new()
	_catalog_scroll.add_child(_catalog_row)
	_catalog_panel.hide()
	var dock: PanelContainer = _centered_panel(bottom, 0)
	dock.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 24, 8))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	dock.add_child(tabs)
	for i: int in range(CATEGORIES.size()):
		var button: Button = HUDTheme.button(CATEGORIES[i], CATEGORY_ICONS[i], "DockButton")
		button.custom_minimum_size.x = 128
		button.toggle_mode = true
		button.pressed.connect(open_category.bind(i))
		tabs.add_child(button)
		_category_buttons.append(button)
	tabs.add_child(_action_button("Bán", "demolish", "bulldozer"))
	_collapse = HUDTheme.button("Đóng", "close")
	_collapse.pressed.connect(close_catalog)
	_collapse.hide()
	tabs.add_child(_collapse)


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
	mission_button.position = Vector2(0, 112)
	mission_button.custom_minimum_size = Vector2(370, 280)
	mission_button.add_theme_stylebox_override("normal", HUDTheme.panel())
	mission_button.pressed.connect(func() -> void: action_requested.emit("mission"))
	_safe.add_child(mission_button)
	var rows := VBoxContainer.new()
	_mission_rows = rows
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rows.offset_left = 18
	rows.offset_right = -18
	rows.offset_top = 12
	rows.offset_bottom = -12
	rows.add_theme_constant_override("separation", 5)
	mission_button.add_child(rows)
	_mission_caption = HUDTheme.label("MỤC TIÊU", 16, HUDTheme.MUTED)
	_mission = HUDTheme.label("", 22)
	_mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_status = HUDTheme.label("", 18, HUDTheme.MUTED)
	_mission_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_progress = ProgressBar.new()
	_mission_progress.max_value = 1.0
	_mission_progress.show_percentage = false
	_mission_progress.custom_minimum_size.y = 4
	_mission_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_line = HUDTheme.label("", 17, HUDTheme.MUTED)
	_mission_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_line.max_lines_visible = 2
	_mission_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_budget_status = HUDTheme.label("", 16, HUDTheme.GREEN)
	for child: Control in [_mission_caption, _mission, _mission_line, _mission_status, _mission_progress, _budget_status]:
		rows.add_child(child)


func _build_camera() -> void:
	var column := VBoxContainer.new()
	column.name = "CameraControls"
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	column.offset_left = -160
	column.offset_right = 0
	column.offset_top = 112
	column.offset_bottom = 292
	_safe.add_child(column)
	column.add_child(_action_button("Xoay góc", "camera_rotate", "rotate"))
	column.add_child(_action_button("Về tâm", "camera_center", "center"))


func _build_menu() -> void:
	_overlay = PanelContainer.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_theme_stylebox_override("panel", HUDTheme.panel(Color(0.06, 0.15, 0.11, 0.75), 0, 24, false))
	_root.add_child(_overlay)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	center.add_child(columns)
	var card := PanelContainer.new()
	_menu_card = card
	card.custom_minimum_size.x = 460
	card.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 28, 28))
	columns.add_child(card)
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 12)
	card.add_child(copy)
	copy.add_child(HUDTheme.label("XÂY DỰNG · KHÁM PHÁ", 13, HUDTheme.GREEN))
	copy.add_child(HUDTheme.label("Từ con\nđường nhỏ", 44))
	copy.add_child(HUDTheme.label("Bắt đầu từ một con đường nhỏ.", 18, HUDTheme.MUTED))
	_resume = _action_button("Tiếp tục xây dựng", "resume", "arrow", "PrimaryButton")
	copy.add_child(_resume)
	_new = _action_button("Thành phố mới", "new", "home", "PrimaryButton")
	copy.add_child(_new)
	_continue = _action_button("Mở thành phố đã lưu", "continue", "city")
	copy.add_child(_continue)
	_menu_save = HBoxContainer.new()
	_menu_save.add_child(_action_button("Lưu thành phố", "save"))
	_menu_save.add_child(_action_button("Mở bản lưu", "load"))
	copy.add_child(_menu_save)
	copy.add_child(_action_button("Khám phá thành phố mẫu", "sample", "arrow"))
	_motion_toggle = CheckButton.new()
	_motion_toggle.text = "Giảm chuyển động"
	_motion_toggle.custom_minimum_size.y = 64
	_motion_toggle.toggled.connect(func(_enabled: bool) -> void: action_requested.emit("toggle_motion"))
	copy.add_child(_motion_toggle)
	_hero = PREVIEW.new()
	_hero.custom_minimum_size = Vector2(450, 460)
	columns.add_child(_hero)


func set_placement_advice(message: String) -> void:
	if not message.is_empty():
		_hint.text = message
		_hint.add_theme_color_override("font_color", HUDTheme.MUTED)


func show_story(story: Dictionary) -> void:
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
	if OS.get_name() == "iOS":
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
