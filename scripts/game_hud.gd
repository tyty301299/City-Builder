extends CanvasLayer
## World-first HUD: task guidance, grouped building choices, explicit confirmation.

signal structure_selected(index: int)
signal action_requested(action: String)
signal scenic_changed(enabled: bool)
signal service_layer_changed(layer: String)
signal confirmation_changed(enabled: bool)
## Water slider: `committed` is false while dragging (live preview), true on release.
signal water_level_requested(value: float, committed: bool)
## Photo mode time-of-day slider (hours, 0–24).
signal photo_hour_requested(hour: float)
## Settings sliders: channel "effects" or "ambience", value 0–1; `committed` on release.
signal volume_requested(channel: String, value: float, committed: bool)

const PREVIEW = preload("res://scripts/structure_preview.gd")
const NAMES: Dictionary = {
	"road-straight": "Đường thẳng", "road-straight-lightposts": "Đường có đèn",
	"road-corner": "Đường góc", "road-split": "Ngã ba", "road-intersection": "Ngã tư",
	"pavement": "Quảng trường", "pavement-fountain": "Đài phun nước",
	"building-small-a": "Nhà vườn", "building-small-b": "Nhà song lập",
	"building-small-c": "Nhà liền kề", "building-small-d": "Chung cư",
	"building-garage": "Cửa hàng góc phố", "grass": "Thảm cỏ",
	"grass-trees": "Vườn cây", "grass-trees-tall": "Cây cao",
	"service-power": "Trạm điện", "service-water": "Trạm nước",
	# World landmarks (Kỳ quan tab).
	"landmark-windmill": "Cối xay gió Hà Lan", "landmark-pagoda": "Chùa năm tầng Nhật Bản",
	"landmark-brandenburg": "Cổng Brandenburg", "landmark-pisa": "Tháp nghiêng Pisa",
	"landmark-bigben": "Tháp Big Ben", "landmark-arc": "Khải Hoàn Môn",
	"landmark-liberty": "Tượng Nữ thần Tự do", "landmark-pyramids": "Kim tự tháp Ai Cập",
	"landmark-colosseum": "Đấu trường La Mã", "landmark-basil": "Nhà thờ Thánh Basil",
	"landmark-redeemer": "Tượng Chúa Cứu Thế", "landmark-taj": "Đền Taj Mahal",
	"landmark-opera": "Nhà hát Opera Sydney", "landmark-eiffel": "Tháp Eiffel",
}
const CATEGORIES: Array[String] = ["Đường sá", "Nhà ở", "Kinh tế", "Dịch vụ", "Cảnh quan", "Kỳ quan"]
const CATEGORY_ICONS: Array[String] = ["road", "home", "shop", "services", "park", "landmark"]
const MODE_LOOK: Dictionary = {
	"campaign": ["building-small-a", Color("f6e3b0"), "3 chương · có ngân sách"],
	"sandbox": ["pavement-fountain", Color("cdebdd"), "Miễn phí · mở mọi công trình"],
	"showcase": ["", Color("f7d6cf"), "Phố mẫu có sẵn để khám phá"],
}
const SPEAKER_COLORS: Dictionary = {"Mai": Color("c8553d"), "Nam": Color("2f8a57"), "Linh": Color("8a6fd1")}
const SERVICE_ICONS: Dictionary = {"roads": "road", "power": "power", "water": "water", "parks": "park"}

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
var _menu_save: VBoxContainer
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
var _mission_rows: HBoxContainer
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
var _stats_button: Button
var _stat_row: HBoxContainer
var _detail_values: Array[Label] = []
var _mission_step: Label
var _mission_icon: TextureRect
var _price_chips: Array[PanelContainer] = []
var _lock_icons: Array[TextureRect] = []
var _dock_buttons: Dictionary[String, Button] = {}
var _mode_art: Dictionary[String, PanelContainer] = {}
var _story_avatar: PanelContainer
var _story_initial: Label
var _story_name: Label
var _toast_tween: Tween
var _catalog_count: Label
var _title_block: VBoxContainer
var _sculpting: bool = false
var _sculpt_layer: Control
var _sculpt_bar: PanelContainer
var _sculpt_card: PanelContainer
var _sculpt_brush: VBoxContainer
var _sculpt_water: HBoxContainer
var _sculpt_tools: Array[Button] = []
var _sculpt_sizes: Array[Button] = []
var _sculpt_strengths: Array[Button] = []
var _sculpt_undo: Button
var _sculpt_undo_count: Label
var _sculpt_undo_badge: PanelContainer
var _water_slider: VSlider
var _water_value: Label
var _water_safe: Label
var _water_dragging: bool = false
var _water_mark: ColorRect
var _safe_water: float = CityTerrain.MAX_WATER
var _coach: PanelContainer
var _sculpt_slide: float = 1.0
var _sculpt_tween: Tween
var _coach_tween: Tween
var _coach_title: Label
var _coach_badge: PanelContainer
## QA only: lay the HUD out inside iPhone landscape insets (as `--simulate-notch`).
var simulate_notch: bool = false
var _toast_queue: Array[String] = []
var _toast_repeat: int = 1
var _toast_message: String = ""
var _toast_advancing: bool = false
var _decorating: bool = false
var _decor_layer: Control
var _decor_bar: PanelContainer
var _decor_card: PanelContainer
var _decor_brushes: Array[Button] = []
var _decor_sizes: Array[Button] = []
var _decor_densities: Array[Button] = []
var _decor_size_box: VBoxContainer
var _decor_undo: Button
var _decor_undo_count: Label
var _decor_undo_badge: PanelContainer
var _decor_count: Label
var _decor_slide: float = 1.0
var _decor_tween: Tween
var _stats_panel: PanelContainer
var _stats_values: Array[Label] = []
var _stats_charts: Array[CityStats.Chart] = []
var _stats_need: Label
var _stats_rows: Array[Dictionary] = []
var _stats_budget: Label
var _stats_note: Label
var _photo: bool = false
var _photo_layer: Control
var _photo_bar: PanelContainer
var _photo_sky: HBoxContainer
var _photo_hour: HSlider
var _photo_time: Label
var _photo_weather: Dictionary[String, Button] = {}
var _photo_hint: PanelContainer
var _photo_tween: Tween
var _flash: ColorRect
var _settings_overlay: PanelContainer
var _settings_card: PanelContainer
var _auto_cycle_toggle: CheckButton
var _effects_slider: HSlider
var _ambience_slider: HSlider
var _effects_value: Label
var _ambience_value: Label
var _quality_buttons: Array[Button] = []
var _auto_cycle_note: Label


## Circular objective progress drawn in place of a flat bar.
class MissionRing extends ProgressBar:
	var tint: Color = HUDTheme.GREEN

	func _init() -> void:
		max_value = 1.0
		show_percentage = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("background", StyleBoxEmpty.new())
		add_theme_stylebox_override("fill", StyleBoxEmpty.new())
		value_changed.connect(func(_value: float) -> void: queue_redraw())

	func _draw() -> void:
		var center: Vector2 = size / 2.0
		var radius: float = minf(size.x, size.y) / 2.0 - 4.0
		draw_circle(center, radius + 3.0, HUDTheme.MINT)
		draw_arc(center, radius, 0.0, TAU, 48, Color("cfe3d4"), 5.0, true)
		var ratio: float = clampf(float(value) / float(max_value), 0.0, 1.0)
		if ratio > 0.0:
			draw_arc(center, radius, -PI / 2.0, -PI / 2.0 + TAU * ratio, 48, tint, 5.0, true)


## Small triangle joining a speaker avatar to the speech bubble.
class BubbleTail extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(18, 36)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(0, 52), Vector2(size.x + 2, 38), Vector2(size.x + 2, 70)]), HUDTheme.SURFACE)


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = HUDTheme.make()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	_build_sculpt()
	_build_decor()
	_build_stats()
	_growth_panel = CityGrowthPanel.new()
	_growth_panel.names = NAMES
	_growth_panel.choice_requested.connect(func(kind: String) -> void: action_requested.emit("growth_" + kind))
	_safe.add_child(_growth_panel)
	_scenic_exit = HUDTheme.button("Hiện giao diện", "eye")
	_scenic_exit.custom_minimum_size = Vector2(280, 84)
	_scenic_exit.add_theme_font_size_override("font_size", 24)
	_scenic_exit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_scenic_exit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_scenic_exit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_scenic_exit.pressed.connect(set_scenic.bind(false))
	_safe.add_child(_scenic_exit)
	_scenic_exit.hide()
	_build_toast()
	_build_menu()
	_build_story()
	_build_photo()
	_build_settings()
	_dialog = ConfirmationDialog.new()
	_dialog.theme = _root.theme
	_dialog.title = "Xác nhận"
	_dialog.dialog_autowrap = true
	# Keep the captured action until our confirmed handler closes the window.
	_dialog.dialog_hide_on_ok = false
	_dialog.get_label().add_theme_font_size_override("font_size", 26)
	_dialog.get_ok_button().text = "Đồng ý"
	_dialog.get_ok_button().theme_type_variation = "PrimaryButton"
	_dialog.get_cancel_button().text = "Quay lại"
	for button: Button in [_dialog.get_ok_button(), _dialog.get_cancel_button()]:
		button.custom_minimum_size = Vector2(200, 84)
		button.add_theme_font_size_override("font_size", 25)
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
	_polish(_root)
	for panel: Control in [_metrics_panel, _service_panel, _project_panel, _growth_panel, _catalog_panel, _context, _stats_panel, _dock_panel, _settings_card]:
		_reveal_on_show(panel)


func initialize(catalog: Array[Structure]) -> void:
	_catalog = catalog
	for i: int in range(catalog.size()):
		if catalog[i].resource_path.get_file().get_basename() == "road-straight":
			_draw_road.text = "Kéo đường · $%d/ô" % catalog[i].price
		var button: Button = HUDTheme.button("", "", "CardButton")
		button.custom_minimum_size = Vector2(184, 222)
		button.toggle_mode = true
		button.tooltip_text = "%s · $%d" % [structure_name(i), catalog[i].price]
		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 8
		content.offset_right = -8
		content.offset_top = 6
		content.offset_bottom = -12
		content.add_theme_constant_override("separation", 2)
		button.add_child(content)
		var preview := PREVIEW.new()
		preview.custom_minimum_size = Vector2(164, 120)
		preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(preview)
		var name_label: Label = HUDTheme.heading(structure_name(i), 21)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Every card keeps one name size and room for two lines, so long names (landmarks)
		# wrap instead of clipping and the row stays even.
		name_label.add_theme_font_size_override("font_size", HUDTheme.MIN_FONT)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.custom_minimum_size = Vector2(160, 60)
		content.add_child(name_label)
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var chip_row := HBoxContainer.new()
		chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_row.add_theme_constant_override("separation", 4)
		chip.add_child(chip_row)
		var lock: TextureRect = HUDTheme.icon_rect("lock", 20, HUDTheme.MUTED)
		lock.hide()
		chip_row.add_child(lock)
		var price: Label = HUDTheme.number("$" + _number(catalog[i].price), 23, HUDTheme.INK)
		price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip_row.add_child(price)
		content.add_child(chip)
		_style_price(chip, price, lock, false, false)
		_lock_labels.append(price)
		_price_chips.append(chip)
		_lock_icons.append(lock)
		button.pressed.connect(_choose_structure.bind(i))
		_press_feedback(button)
		_catalog_row.add_child(button)
		_previews.append(preview)
		_buttons.append(button)
	_build_mode_art()
	_filter_catalog()


func structure_name(index: int) -> String:
	return str(NAMES.get(_catalog[index].resource_path.get_file().get_basename(), "Công trình"))


func update_city(cash: int, index: int, mode: int, reason: String, inspecting: bool = false, creative: bool = false) -> void:
	if mode != 0 or inspecting:
		set_growth_visible(false)
	if _scenic and mode != 0:
		set_scenic(false)
	_creative = creative
	HUDTheme.set_display_text(_cash, "Miễn phí" if creative else "$" + _number(cash))
	_mode = mode
	if mode != 0:
		set_service_layer("")
		set_project_visible(false)
		if mode in [1, 3]:
			_active_category = _category_of(index)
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
	_fit_stats()


func update_metrics(map: DataMap, economy: CityEconomy) -> void:
	var plot_size: int = CityDevelopment.plot_size(map.plot_tier)
	_land.text = "%d×%d" % [plot_size, plot_size]
	_land.tooltip_text = "Đất %d×%d · Xem khu đất và điều kiện mở rộng" % [plot_size, plot_size]
	HUDTheme.set_display_text(_population, "%s / %s" % [_number(map.population), _number(economy.housing_capacity)])
	HUDTheme.set_display_text(_happiness, "%d%%" % economy.happiness)
	var cost := economy.operating_cost(map)
	var net: int = economy.revenue(map.population) - cost
	HUDTheme.set_display_text(_income, ("+$" if net >= 0 else "−$") + _number(absi(net)))
	if map.is_creative():
		HUDTheme.set_display_text(_income, "$0")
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
	var total: int = CityScenario.CAMPAIGN.objectives.size()
	_mission_step.text = "%d/%d" % [mini(map.completed_objectives.size() + 1, total), total]
	_mission_step.visible = not map.is_creative() and not CityScenario.current(map).is_empty()
	_mission_icon.visible = not _mission_step.visible
	_mission_icon.texture = load("res://sprites/ui/%s.svg" % ("sparkle" if map.is_creative() else "star")) as Texture2D
	_mission_button.tooltip_text = "Xem nhu cầu dịch vụ" if map.is_creative() else "Xem gợi ý xây cho mục tiêu"
	_mission_button.accessibility_name = "%s · %s · %s" % [_mission_caption.text, _mission.text, _mission_status.text]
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
	for i: int in range(_detail_values.size()):
		var source: Label = [_cash, _population, _happiness, _income][i]
		HUDTheme.set_display_text(_detail_values[i], source.text)
		_detail_values[i].add_theme_color_override("font_color", source.get_theme_color("font_color"))
	_size_mission()
	for i: int in range(_lock_labels.size()):
		var locked: bool = not map.is_creative() and map.peak_population < _catalog[i].unlock_population
		_lock_labels[i].text = "Miễn phí" if map.is_creative() else ("%d dân" % _catalog[i].unlock_population if locked else "$" + _number(_catalog[i].price))
		_style_price(_price_chips[i], _lock_labels[i], _lock_icons[i], locked, map.is_creative())
		_previews[i].modulate = Color(1, 1, 1, 0.45) if locked else Color.WHITE
		_buttons[i].tooltip_text = structure_name(i) + (" · Miễn phí" if map.is_creative() else (" · Mở từ %d dân" % _catalog[i].unlock_population if locked else " · $%d" % _catalog[i].price))
	_fit_stats()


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
	set_stats_visible(false)
	set_project_visible(false)
	set_service_layer("")
	set_scenic(false)
	_metrics_panel.hide()
	_overlay.show()
	# The title screen owns the frame; game controls fade out behind it.
	_safe.modulate.a = 0.0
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
	_slot_status.text = "Đã có bản lưu · Mở để tiếp tục" if available else "Chưa có bản lưu"
	_slot_status.add_theme_color_override("font_color", HUDTheme.GREEN_DARK if available else HUDTheme.MUTED)
	match selected_play_mode:
		"campaign": _menu_subtitle.text = "Chơi theo 3 chương. Quản lý tiền và dịch vụ để phát triển thành phố."
		"sandbox": _menu_subtitle.text = "Xây miễn phí, mở mọi công trình. Nhà vẫn cần đường, điện và nước."
		"showcase": _menu_subtitle.text = "Bố cục có sẵn để khám phá và sửa miễn phí. Có bản lưu riêng."


func hide_menu() -> void:
	_overlay.hide()
	_safe.modulate.a = 1.0


## One toast at a time, never stacked: a repeat of the showing message counts up
## ("×2"), others wait in a short queue and the current one steps aside sooner.
func show_notice(message: String) -> void:
	if message.is_empty():
		return
	if _toast.visible and message == _toast_message:
		_toast_repeat += 1
		_toast_label.text = "%s  ×%d" % [message, _toast_repeat]
		_toast_timer.start(2.6)
		return
	if _toast.visible and _toast_timer.time_left > 0.0:
		if not _toast_queue.has(message) and message != _toast_message:
			_toast_queue.append(message)
			if _toast_queue.size() > 3:
				_toast_queue.pop_front()
		_toast_timer.start(minf(_toast_timer.time_left, 1.1))
		return
	_present_toast(message)


func _present_toast(message: String) -> void:
	_toast_message = message
	_toast_repeat = 1
	_toast_label.text = message
	_toast_advancing = true
	_toast.show()
	_toast_advancing = false
	if _toast_tween != null:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast.scale = Vector2.ONE
	_toast.pivot_offset = _toast.size / 2.0
	if not _reduced_motion():
		_toast.modulate.a = 0.0
		_toast.scale = Vector2(0.92, 0.92)
		_toast_tween = _toast.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.16)
		_toast_tween.tween_property(_toast, "scale", Vector2.ONE, 0.22)
	_toast_timer.start(2.6 if _toast_queue.is_empty() else 1.6)


func _fade_toast() -> void:
	if _reduced_motion() or not _toast.visible:
		_next_toast()
		return
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = _toast.create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.2)
	_toast_tween.tween_callback(_next_toast)


func _next_toast() -> void:
	_toast_advancing = true
	_toast.hide()
	_toast_advancing = false
	_toast_message = ""
	if not _toast_queue.is_empty():
		_present_toast(_toast_queue.pop_front())


func _reduced_motion() -> bool:
	return _motion_toggle != null and _motion_toggle.button_pressed


func confirm_action(action: String, message: String) -> void:
	set_growth_visible(false)
	_pending_action = action
	_dialog.dialog_text = message
	_dialog.popup_centered(Vector2i(660, 250))


func cancel_confirmation() -> void:
	_pending_action = ""
	_dialog.hide()


func open_category(category: int) -> void:
	set_project_visible(false)
	set_service_layer("")
	set_scenic(false)
	set_stats_visible(false)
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
	_active_category = _category_of(index)
	structure_selected.emit(index)
	Audio.play("sounds/toggle.ogg", -28)


func _filter_catalog() -> void:
	var count: int = 0
	for i: int in range(_buttons.size()):
		_buttons[i].visible = _category_of(i) == _active_category
		if _buttons[i].visible:
			count += 1
			if _catalog_open and _previews[i].texture == null:
				_previews[i].setup(_catalog[i].model)
	_catalog_title.text = CATEGORIES[_active_category]
	_catalog_count.text = "%d công trình" % count
	_draw_road.visible = _active_category == 0
	_catalog_scroll.scroll_horizontal = 0


func _update_categories() -> void:
	for i: int in range(_category_buttons.size()):
		_category_buttons[i].set_pressed_no_signal(i == _active_category and (_catalog_open or _mode == 1))
	_sync_toolbar()


func _size_mission() -> void:
	if _mission_rows == null:
		return
	_mission_button.custom_minimum_size.y = 84
	_mission_button.size.y = 84
	_mission_button.visible = _mode == 0 and not _sculpting and not _decorating and not _photo and not stats_visible() and not _catalog_open and not _scenic and not _metrics_panel.visible and not _context.visible and _service_layer.is_empty() and not _project_panel.visible and (_growth_panel == null or not _growth_panel.visible)
	_sync_dock()


func _sync_dock() -> void:
	if _dock_buttons.is_empty():
		return
	_dock_buttons["services"].theme_type_variation = "DockActive" if not _service_layer.is_empty() else "DockButton"
	_dock_buttons["neighborhood"].theme_type_variation = "DockActive" if _project_panel != null and _project_panel.visible else "DockButton"
	_dock_buttons["stats"].theme_type_variation = "DockActive" if stats_visible() else "DockButton"


func _sync_toolbar() -> void:
	if _dock_panel != null:
		_dock_panel.visible = not _sculpting and not _decorating and not _photo and not stats_visible() and not _catalog_open and not _context.visible and (_growth_panel == null or not _growth_panel.visible)
	_size_mission()


func _toggle_details() -> void:
	set_stats_visible(false)
	set_growth_visible(false)
	set_project_visible(false)
	set_service_layer("")
	_metrics_panel.visible = not _metrics_panel.visible
	_size_mission()


func _hide_details() -> void:
	_metrics_panel.hide()
	_size_mission()


func set_scenic(enabled: bool) -> void:
	set_stats_visible(false)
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


## Landmarks have their own tab; everything else goes by kind.
func _category_of(index: int) -> int:
	return 5 if CityEconomy.is_landmark(_catalog[index]) else _category_for(_catalog[index].kind)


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
	var resources := HUDTheme.button("", "", "FlatButton")
	_stats_button = resources
	resources.name = "CityStats"
	resources.custom_minimum_size = Vector2(620, 84)
	resources.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	resources.tooltip_text = "Xem thu chi, dịch vụ và gợi ý phát triển"
	resources.accessibility_name = "Chỉ số thành phố"
	resources.pressed.connect(_toggle_details)
	_stat_row = HBoxContainer.new()
	_stat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stat_row.add_theme_constant_override("separation", 8)
	resources.add_child(_stat_row)
	_cash = _stat(_stat_row, "Ngân sách", "coins", HUDTheme.GOLD, 172, HUDTheme.GOLD_TEXT)
	_population = _stat(_stat_row, "Cư dân / chỗ ở", "people", HUDTheme.WATER, 164)
	_happiness = _stat(_stat_row, "Hài lòng", "smile", Color("e58a7e"), 132)
	_income = _stat(_stat_row, "Lãi / 10 giây", "income", HUDTheme.GREEN, 148)
	top.add_child(resources)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(_round_action("gear", "settings", "Cài đặt"))
	top.add_child(_round_action("menu", "menu", "Menu"))
	_metrics_panel = PanelContainer.new()
	_metrics_panel.name = "CityDetails"
	_metrics_panel.position = Vector2(0, 96)
	_metrics_panel.custom_minimum_size.x = 540
	_metrics_panel.add_theme_stylebox_override("panel", _side_card())
	_safe.add_child(_metrics_panel)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 6)
	_metrics_panel.add_child(details)
	details.add_child(_panel_heading("Thành phố của bạn", "close", _hide_details, "Đóng chi tiết"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	details.add_child(grid)
	var captions: Array = [["Ngân sách", "coins", HUDTheme.GOLD], ["Cư dân / chỗ ở", "people", HUDTheme.WATER], ["Hài lòng", "smile", Color("e58a7e")], ["Lãi / 10 giây", "income", HUDTheme.GREEN]]
	for caption: Array in captions:
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE_DIM, 16, 6, false))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		cell.add_child(row)
		row.add_child(HUDTheme.badge(str(caption[1]), 46, caption[2]))
		var copy := VBoxContainer.new()
		copy.add_theme_constant_override("separation", 0)
		copy.add_child(HUDTheme.label(str(caption[0]), 21, HUDTheme.MUTED))
		var value: Label = HUDTheme.number("0", 30)
		copy.add_child(value)
		row.add_child(copy)
		grid.add_child(cell)
		_detail_values.append(value)
	_budget_status = HUDTheme.label("", 22, HUDTheme.GREEN)
	details.add_child(_budget_status)
	_service_status = HUDTheme.label("", 22)
	details.add_child(_service_status)
	_mission_line = HUDTheme.label("", 22, HUDTheme.MUTED)
	_mission_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_line.custom_minimum_size.x = 500
	details.add_child(_mission_line)
	_metrics_panel.hide()


func _stat(row: HBoxContainer, caption: String, icon_name: String, tint: Color, width: int, text_color: Color = HUDTheme.INK) -> Label:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.custom_minimum_size = Vector2(width, 66)
	chip.tooltip_text = caption
	var style: StyleBoxFlat = HUDTheme.panel(HUDTheme.SURFACE, 33, 0)
	style.content_margin_left = 6
	style.content_margin_right = 16
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	style.border_color = Color(tint, 0.55)
	style.border_width_bottom = 3
	chip.add_theme_stylebox_override("panel", style)
	var values := HBoxContainer.new()
	values.mouse_filter = Control.MOUSE_FILTER_IGNORE
	values.add_theme_constant_override("separation", 8)
	chip.add_child(values)
	values.add_child(HUDTheme.badge(icon_name, 50, tint))
	var value: Label = HUDTheme.number("0", 31, text_color)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	values.add_child(value)
	row.add_child(chip)
	return value


func _fit_stats() -> void:
	if _stats_button != null:
		_stats_button.custom_minimum_size.x = _stat_row.get_combined_minimum_size().x


func _build_bottom() -> void:
	var bottom := VBoxContainer.new()
	bottom.name = "Bottom"
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_safe.add_child(bottom)
	_context = _centered_panel(bottom, 0)
	_context.name = "Context"
	_context.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 28, 8))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	_context.add_child(actions)
	_cancel = _tile(_action_button("Hủy", "cancel", "close"))
	_cancel.pressed.connect(close_catalog)
	actions.add_child(_cancel)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 0)
	_selection = HUDTheme.heading("", 26)
	_selection.clip_text = true
	_selection.custom_minimum_size.x = 380
	_hint = HUDTheme.label("", 21, HUDTheme.MUTED)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = 380
	_hint.max_lines_visible = 2
	info.add_child(_selection)
	info.add_child(_hint)
	actions.add_child(info)
	_rotate = _tile(_action_button("Xoay", "rotate", "rotate"))
	_move = _tile(_action_button("Di chuyển", "move", "move"))
	_move.hide()
	_upgrade = _tile(_action_button("Nâng cấp", "upgrade", "upgrade"))
	_upgrade.hide()
	_confirm = _action_button("Xây", "confirm", "check", "PrimaryButton")
	_confirm.custom_minimum_size = Vector2(236, 84)
	_confirm.add_theme_font_size_override("font_size", 26)
	for button: Button in [_rotate, _move, _upgrade, _confirm]:
		actions.add_child(button)
	_context.hide()
	_catalog_panel = _centered_panel(bottom, 940)
	_catalog_panel.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 28, 10))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	_catalog_panel.add_child(rows)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	rows.add_child(tabs)
	for i: int in range(CATEGORIES.size()):
		var button: Button = HUDTheme.button("", CATEGORY_ICONS[i], "TabButton")
		button.custom_minimum_size = Vector2(88, 84)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 36)
		button.tooltip_text = CATEGORIES[i]
		button.accessibility_name = CATEGORIES[i]
		button.toggle_mode = true
		button.pressed.connect(open_category.bind(i))
		tabs.add_child(button)
		_category_buttons.append(button)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_theme_constant_override("separation", -2)
	var heading_gap := Control.new()
	heading_gap.custom_minimum_size.x = 6
	tabs.add_child(heading_gap)
	tabs.add_child(heading)
	_catalog_title = HUDTheme.heading("", 27)
	heading.add_child(_catalog_title)
	_catalog_count = HUDTheme.label("", 21, HUDTheme.MUTED)
	heading.add_child(_catalog_count)
	_draw_road = _action_button("Kéo đường · $25/ô", "road", "road", "PrimaryButton")
	_draw_road.custom_minimum_size.y = 84
	_draw_road.add_theme_font_size_override("font_size", 23)
	tabs.add_child(_draw_road)
	_collapse = HUDTheme.round_button("close", "Đóng danh mục")
	_collapse.custom_minimum_size = Vector2(84, 84)
	_collapse.pressed.connect(close_catalog)
	tabs.add_child(_collapse)
	_catalog_scroll = ScrollContainer.new()
	_catalog_scroll.custom_minimum_size.y = 228
	_catalog_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rows.add_child(_catalog_scroll)
	_catalog_row = HBoxContainer.new()
	_catalog_row.add_theme_constant_override("separation", 10)
	_catalog_scroll.add_child(_catalog_row)
	_catalog_panel.hide()
	_dock_panel = _centered_panel(bottom, 0)
	_dock_panel.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 30, 6))
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 2)
	_dock_panel.add_child(tools)
	var build_button: Button = _tile(HUDTheme.button("Xây dựng", "build", "PrimaryButton"))
	build_button.custom_minimum_size.x = 132
	build_button.pressed.connect(_toggle_catalog)
	tools.add_child(build_button)
	_demolish = _tile(_action_button("Bán", "demolish", "bulldozer", "DockButton"))
	tools.add_child(_demolish)
	_dock_buttons["services"] = _tile(_action_button("Dịch vụ", "services", "services", "DockButton"))
	_dock_buttons["neighborhood"] = _tile(_action_button("Khu phố", "neighborhood", "park", "DockButton"))
	tools.add_child(_dock_buttons["services"])
	tools.add_child(_dock_buttons["neighborhood"])
	_dock_buttons["terrain"] = _tile(_action_button("Địa hình", "terrain", "terrain", "DockButton"))
	tools.add_child(_dock_buttons["terrain"])
	_dock_buttons["decor"] = _tile(_action_button("Cây cối", "decor", "tree", "DockButton"))
	tools.add_child(_dock_buttons["decor"])
	_dock_buttons["stats"] = _tile(_action_button("Thống kê", "stats", "chart", "DockButton"))
	tools.add_child(_dock_buttons["stats"])
	_dock_buttons["photo"] = _tile(_action_button("Chụp ảnh", "photo", "camera", "DockButton"))
	tools.add_child(_dock_buttons["photo"])
	for id: String in _dock_buttons:
		_dock_buttons[id].custom_minimum_size.x = 112


## Icon above a short caption: compact, thumb-sized tool button.
func _tile(button: Button) -> Button:
	button.custom_minimum_size = Vector2(maxf(button.custom_minimum_size.x, 118), 84)
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_constant_override("icon_max_width", 30)
	button.add_theme_constant_override("h_separation", 2)
	button.accessibility_name = button.text
	return button


func _centered_panel(parent: VBoxContainer, width: int) -> PanelContainer:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	return panel


func _panel_heading(title_text: String, icon_name: String, on_close: Callable, close_text: String) -> HBoxContainer:
	var heading := HBoxContainer.new()
	var title: Label = HUDTheme.heading(title_text, 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(title)
	var dismiss: Button = HUDTheme.round_button(icon_name, close_text)
	dismiss.custom_minimum_size = Vector2(84, 84)
	dismiss.pressed.connect(on_close)
	heading.add_child(dismiss)
	return heading


func _build_mission() -> void:
	var mission_button: Button = HUDTheme.button("")
	_mission_button = mission_button
	mission_button.name = "Mission"
	mission_button.position = Vector2(0, 96)
	mission_button.custom_minimum_size = Vector2(490, 84)
	mission_button.tooltip_text = "Chạm để xem vị trí và công trình gợi ý"
	var normal: StyleBoxFlat = HUDTheme.face(HUDTheme.SURFACE, 26, HUDTheme.LINE)
	var pressed: StyleBoxFlat = HUDTheme.face(Color("f6f0df"), 26, HUDTheme.LINE, 0.0, 2)
	for state: String in ["normal", "hover", "focus"]:
		mission_button.add_theme_stylebox_override(state, normal)
	mission_button.add_theme_stylebox_override("pressed", pressed)
	mission_button.pressed.connect(func() -> void: action_requested.emit("mission"))
	_safe.add_child(mission_button)
	var rows := HBoxContainer.new()
	_mission_rows = rows
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rows.offset_left = 10
	rows.offset_right = -12
	rows.offset_top = 6
	rows.offset_bottom = -9
	rows.add_theme_constant_override("separation", 10)
	mission_button.add_child(rows)
	var ring_box := Control.new()
	ring_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring_box.custom_minimum_size = Vector2(68, 68)
	ring_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rows.add_child(ring_box)
	_mission_progress = MissionRing.new()
	_mission_progress.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring_box.add_child(_mission_progress)
	_mission_step = HUDTheme.number("1/12", 21, HUDTheme.GREEN_DARK)
	_mission_step.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mission_step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_step.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ring_box.add_child(_mission_step)
	_mission_icon = HUDTheme.icon_rect("star", 30, HUDTheme.GOLD)
	_mission_icon.set_anchors_preset(Control.PRESET_CENTER)
	_mission_icon.offset_left = -14
	_mission_icon.offset_right = 14
	_mission_icon.offset_top = -14
	_mission_icon.offset_bottom = 14
	_mission_icon.hide()
	ring_box.add_child(_mission_icon)
	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.add_theme_constant_override("separation", 0)
	rows.add_child(copy)
	_mission_caption = HUDTheme.label("MỤC TIÊU", 21, HUDTheme.GREEN)
	_mission_caption.clip_text = true
	_mission_caption.hide()
	_mission = HUDTheme.heading("", 25)
	_mission.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mission.clip_text = true
	_mission_status = HUDTheme.label("", 21, HUDTheme.MUTED)
	_mission_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mission_status.clip_text = true
	for child: Control in [_mission_caption, _mission, _mission_status]:
		copy.add_child(child)
	rows.add_child(HUDTheme.icon_rect("arrow", 24, Color(HUDTheme.GREEN, 0.7)))


func _build_camera() -> void:
	var column := VBoxContainer.new()
	column.name = "CameraControls"
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	column.offset_left = -80
	column.offset_right = 0
	column.offset_left = -84
	column.offset_top = 96
	column.offset_bottom = 360
	column.add_theme_constant_override("separation", 6)
	_safe.add_child(column)
	column.add_child(_round_action("rotate", "camera_rotate", "Xoay góc nhìn"))
	column.add_child(_round_action("center", "camera_center", "Xem toàn thành phố"))
	_land = _round_action("land", "land", "Xem khu đất và điều kiện mở rộng")
	_land.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	_land.add_theme_constant_override("icon_max_width", 20)
	_land.add_theme_constant_override("h_separation", 0)
	_land.add_theme_font_override("font", HUDTheme.display_font())
	_land.add_theme_font_size_override("font_size", 21)
	_land.text = "16×16"
	column.add_child(_land)


func _build_service_panel() -> void:
	_service_panel = PanelContainer.new()
	_service_panel.position = Vector2(0, 96)
	_service_panel.custom_minimum_size.x = 540
	_service_panel.add_theme_stylebox_override("panel", _side_card())
	_safe.add_child(_service_panel)
	var rows := VBoxContainer.new()
	_service_panel.add_child(rows)
	var heading: HBoxContainer = _panel_heading("Bản đồ dịch vụ", "close", func() -> void: action_requested.emit("service_close"), "Đóng bản đồ dịch vụ")
	rows.add_child(heading)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	for layer: String in CityServiceView.LAYERS:
		var button: Button = _action_button(str(CityServiceView.NAMES[layer]), "service_" + layer, str(SERVICE_ICONS.get(layer, "services")), "TabButton")
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(120, 84)
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_font_size_override("font_size", 21)
		button.add_theme_constant_override("icon_max_width", 26)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_service_buttons[layer] = button
		tabs.add_child(button)
	rows.add_child(tabs)
	_service_summary = HUDTheme.label("", 22)
	_service_summary.custom_minimum_size.x = 500
	_service_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_service_summary)
	var legend: Label = HUDTheme.label("✓ Đáp ứng    − Cần thêm    × Chưa nối/thiếu\n+ Nguồn phục vụ · Chạm công trình để xem chi tiết", 21, HUDTheme.MUTED)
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
		set_stats_visible(false)
		set_project_visible(false)
		_metrics_panel.hide()
		close_catalog()
	_size_mission()
	if changed:
		service_layer_changed.emit(layer)


func _build_project_panel() -> void:
	_project_panel = PanelContainer.new()
	_project_panel.position = Vector2(0, 96)
	_project_panel.custom_minimum_size.x = 540
	_project_panel.add_theme_stylebox_override("panel", _side_card())
	_safe.add_child(_project_panel)
	var rows := VBoxContainer.new()
	_project_panel.add_child(rows)
	rows.add_child(_panel_heading("Góc sinh hoạt chung", "close", func() -> void: action_requested.emit("project_close"), "Đóng"))
	var description: Label = HUDTheme.label("DỰ ÁN TÙY CHỌN\nĐặt đài phun nước cạnh đường nối, trong 3 ô theo cạnh lưới quanh ít nhất 3 nhà.", 21)
	description.custom_minimum_size.x = 500
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(description)
	_project_status = HUDTheme.heading("", 23, HUDTheme.GREEN)
	_project_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_project_status.custom_minimum_size.x = 500
	rows.add_child(_project_status)
	_project_note = HUDTheme.label("", 21, HUDTheme.MUTED)
	_project_note.custom_minimum_size.x = 500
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
		set_stats_visible(false)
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
	set_stats_visible(false)
	close_catalog()
	_growth_panel.update_options(options)
	_growth_panel.show()
	_sync_toolbar()


func set_growth_visible(enabled: bool) -> void:
	if _growth_panel == null:
		return
	_growth_panel.visible = enabled
	_sync_toolbar()


func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.name = "Toast"
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var style: StyleBoxFlat = HUDTheme.panel(Color(HUDTheme.INK, 0.9), 24, 0)
	style.content_margin_left = 10
	style.content_margin_right = 20
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.shadow_size = 8
	_toast.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_toast.add_child(row)
	row.add_child(HUDTheme.badge("sparkle", 38, HUDTheme.GOLD))
	_toast_label = HUDTheme.label("", 23, HUDTheme.SURFACE)
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toast_label.max_lines_visible = 2
	row.add_child(_toast_label)
	_root.add_child(_toast)
	_toast.hide()
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(_fade_toast)
	add_child(_toast_timer)
	_toast_label.resized.connect(_place_toast)
	_toast.resized.connect(_place_toast)
	# Hidden from outside (story, scenic, reviews): drop what was waiting too.
	_toast.visibility_changed.connect(func() -> void:
		if not _toast.visible and not _toast_advancing:
			_toast_queue.clear()
			_toast_message = ""
	)


func _place_toast() -> void:
	if _toast == null or _safe == null:
		return
	var width: float = minf(560.0, _toast_label.get_theme_font("font").get_string_size(_toast_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 4.0)
	_toast_label.custom_minimum_size.x = maxf(80.0, width)
	_toast.size = Vector2.ZERO
	_toast.offset_left = -_toast.get_combined_minimum_size().x / 2.0
	_toast.offset_right = _toast.get_combined_minimum_size().x / 2.0
	_toast.offset_top = _safe.position.y + 194.0
	_toast.pivot_offset = _toast.size / 2.0


func _build_menu() -> void:
	_overlay = PanelContainer.new()
	_overlay.name = "Menu"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_theme_stylebox_override("panel", _scrim(0.25, 0.78))
	_root.add_child(_overlay)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	center.add_child(column)
	_title_block = VBoxContainer.new()
	_title_block.add_theme_constant_override("separation", -10)
	column.add_child(_title_block)
	_menu_caption = HUDTheme.heading("CHỌN CÁCH CHƠI", 25, HUDTheme.GOLD)
	_menu_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_caption.add_theme_color_override("font_outline_color", Color(HUDTheme.INK, 0.85))
	_menu_caption.add_theme_constant_override("outline_size", 8)
	_title_block.add_child(_menu_caption)
	var title: Label = HUDTheme.heading("Từ con đường nhỏ", 84, HUDTheme.SURFACE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color("1d3a28"))
	title.add_theme_constant_override("outline_size", 20)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	title.add_theme_constant_override("shadow_offset_y", 7)
	title.add_theme_constant_override("shadow_offset_x", 0)
	_title_block.add_child(title)
	var card := PanelContainer.new()
	_menu_card = card
	card.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 36, 24))
	column.add_child(card)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	card.add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	body.add_child(left)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 14)
	left.add_child(modes)
	for mode: String in CitySlots.MODES:
		modes.add_child(_mode_card(mode))
	_menu_subtitle = HUDTheme.label("", 24, HUDTheme.MUTED)
	_menu_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_subtitle.custom_minimum_size = Vector2(796, 0)
	left.add_child(_menu_subtitle)
	var settings: Button = _action_button("Cài đặt · âm thanh, đồ họa, chuyển động", "settings", "gear")
	settings.custom_minimum_size.y = 84
	settings.alignment = HORIZONTAL_ALIGNMENT_LEFT
	settings.add_theme_font_size_override("font_size", 25)
	left.add_child(settings)
	_motion_toggle = _setting_toggle("Giảm chuyển động", "toggle_motion")
	_sound_toggle = _setting_toggle("Âm thanh", "toggle_sound")
	_sound_toggle.button_pressed = true
	_auto_cycle_toggle = _setting_toggle("Tự động ngày đêm", "toggle_auto_cycle")
	_auto_cycle_toggle.button_pressed = true
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 350
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)
	_menu_save = VBoxContainer.new()
	_menu_save.add_theme_constant_override("separation", 10)
	_resume = _action_button("Tiếp tục chơi", "resume", "play", "PrimaryButton")
	var save_current: Button = _action_button("Lưu hiện tại", "save", "save")
	for button: Button in [_resume, save_current]:
		button.custom_minimum_size.y = 84
		button.add_theme_font_size_override("font_size", 27)
		_menu_save.add_child(button)
	right.add_child(_menu_save)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(push)
	_slot_status = HUDTheme.heading("", 23, HUDTheme.GREEN_DARK)
	_slot_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slot_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(_slot_status)
	_new = HUDTheme.button("Tạo chiến dịch", "sparkle", "PrimaryButton")
	_new.pressed.connect(func() -> void: action_requested.emit("new_" + selected_play_mode))
	_continue = HUDTheme.button("Mở bản lưu", "play")
	_continue.pressed.connect(func() -> void: action_requested.emit("open_" + selected_play_mode))
	for button: Button in [_continue, _new]:
		button.custom_minimum_size.y = 84
		button.add_theme_font_size_override("font_size", 27)
		right.add_child(button)


func _mode_card(mode: String) -> Button:
	var look: Array = MODE_LOOK[mode]
	var button: Button = HUDTheme.button("", "", "CardButton")
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(256, 296)
	button.accessibility_name = str(CitySlots.NAMES[mode])
	button.tooltip_text = str(look[2])
	button.pressed.connect(select_play_mode.bind(mode))
	_play_mode_buttons[mode] = button
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 10
	content.offset_right = -10
	content.offset_top = 10
	content.offset_bottom = -14
	content.add_theme_constant_override("separation", 4)
	button.add_child(content)
	var art := PanelContainer.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.custom_minimum_size = Vector2(0, 204)
	art.add_theme_stylebox_override("panel", HUDTheme.panel(look[1], 20, 0, false))
	content.add_child(art)
	_mode_art[mode] = art
	var name_label: Label = HUDTheme.heading(str(CitySlots.NAMES[mode]), 32)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(name_label)
	return button


## Mode cards show real 3D models, rendered once into small textures.
func _build_mode_art() -> void:
	for mode: String in _mode_art:
		var art: PanelContainer = _mode_art[mode]
		if art.get_child_count() > 0:
			continue
		var preview := PREVIEW.new()
		art.add_child(preview)
		var model_name: String = str(MODE_LOOK[mode][0])
		if model_name.is_empty():
			preview.setup(_catalog[0].model, _catalog)
		else:
			for structure: Structure in _catalog:
				if structure.resource_path.get_file().get_basename() == model_name:
					preview.setup(structure.model)


func _side_card() -> StyleBoxFlat:
	var style: StyleBoxFlat = HUDTheme.panel(HUDTheme.SURFACE, 26, 18)
	style.content_margin_top = 8
	style.content_margin_right = 10
	return style


func _scrim(top: float, bottom: float) -> StyleBoxTexture:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.07, 0.1, 0.07, top))
	gradient.set_color(1, Color(0.05, 0.08, 0.06, bottom))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 128
	var style := StyleBoxTexture.new()
	style.texture = texture
	return style


func set_placement_advice(message: String) -> void:
	if not message.is_empty():
		_hint.text = message
		_hint.add_theme_color_override("font_color", HUDTheme.MUTED)


func show_story(story: Dictionary) -> void:
	set_scenic(false)
	set_stats_visible(false)
	_metrics_panel.hide()
	_story_id = str(story.id)
	_story_caption.text = str(story.eyebrow)
	_story_title.text = str(story.title)
	_story_speaker.text = str(story.speaker)
	_story_body.text = str(story.body)
	_story_button.text = str(story.button)
	_story_icon.texture = load("res://sprites/ui/%s.svg" % str(story.icon)) as Texture2D
	var speaker_name: String = str(story.speaker).get_slice(" · ", 0).strip_edges()
	var given: String = speaker_name.get_slice(" ", speaker_name.get_slice_count(" ") - 1)
	_story_name.text = speaker_name
	HUDTheme.set_display_text(_story_initial, given.substr(0, 1).to_upper())
	var tint: Color = SPEAKER_COLORS.get(given, HUDTheme.WATER)
	_story_avatar.add_theme_stylebox_override("panel", _avatar_style(tint))
	_story_speaker.add_theme_color_override("font_color", tint.darkened(0.15))
	close_catalog()
	_story_overlay.show()
	_toast.hide()


func hide_story() -> void:
	_story_overlay.hide()
	_story_id = ""


func _avatar_style(tint: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = HUDTheme.panel(tint, 60, 0)
	style.border_color = HUDTheme.SURFACE
	style.set_border_width_all(6)
	style.shadow_size = 10
	return style


func _build_story() -> void:
	_story_overlay = PanelContainer.new()
	_story_overlay.name = "StoryOverlay"
	_story_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_story_overlay.add_theme_stylebox_override("panel", _scrim(0.05, 0.7))
	_root.add_child(_story_overlay)
	var stack := VBoxContainer.new()
	_story_overlay.add_child(stack)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(push)
	var center := CenterContainer.new()
	stack.add_child(center)
	var bottom_gap := Control.new()
	bottom_gap.custom_minimum_size.y = 12
	stack.add_child(bottom_gap)
	_story_card = PanelContainer.new()
	_story_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(_story_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	_story_card.add_child(row)
	var speaker := VBoxContainer.new()
	speaker.add_theme_constant_override("separation", 6)
	speaker.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	speaker.custom_minimum_size.x = 160
	row.add_child(speaker)
	_story_avatar = PanelContainer.new()
	_story_avatar.custom_minimum_size = Vector2(140, 140)
	_story_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_story_avatar.add_theme_stylebox_override("panel", _avatar_style(HUDTheme.WATER))
	speaker.add_child(_story_avatar)
	_story_initial = HUDTheme.number("M", 72, HUDTheme.SURFACE)
	_story_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_story_avatar.add_child(_story_initial)
	_story_name = HUDTheme.heading("", 28, HUDTheme.SURFACE)
	_story_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_name.add_theme_color_override("font_outline_color", Color("1d3a28"))
	_story_name.add_theme_constant_override("outline_size", 8)
	speaker.add_child(_story_name)
	row.add_child(BubbleTail.new())
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 28, 24))
	row.add_child(bubble)
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 6)
	bubble.add_child(copy)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	copy.add_child(top)
	_story_icon = HUDTheme.icon_rect("home", 26, HUDTheme.GREEN)
	top.add_child(_story_icon)
	_story_caption = HUDTheme.heading("", 21, HUDTheme.GREEN)
	_story_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_story_caption)
	_story_title = HUDTheme.heading("", 38)
	_story_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_title.custom_minimum_size.x = 820
	copy.add_child(_story_title)
	_story_speaker = HUDTheme.label("", 22, HUDTheme.GREEN)
	copy.add_child(_story_speaker)
	_story_body = HUDTheme.label("", 26, HUDTheme.INK)
	_story_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_body.custom_minimum_size.x = 820
	copy.add_child(_story_body)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	copy.add_child(actions)
	var pause: Button = _action_button("Lưu và tạm dừng", "story_pause", "save")
	pause.custom_minimum_size.x = 0
	pause.add_theme_font_size_override("font_size", 22)
	actions.add_child(pause)
	_story_button = HUDTheme.button("", "arrow", "PrimaryButton")
	_story_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_story_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_story_button.pressed.connect(func() -> void: action_requested.emit("story_continue"))
	actions.add_child(_story_button)
	_story_overlay.hide()


func _action_button(text: String, action: String, icon_name: String = "", variation: String = "Button") -> Button:
	var button: Button = HUDTheme.button(text, icon_name, variation)
	button.pressed.connect(func() -> void: action_requested.emit(action))
	return button


func _round_action(icon_name: String, action: String, description: String) -> Button:
	var button: Button = HUDTheme.round_button(icon_name, description)
	button.pressed.connect(func() -> void: action_requested.emit(action))
	return button


func _style_price(chip: PanelContainer, price: Label, lock: TextureRect, locked: bool, creative: bool) -> void:
	var color: Color = Color("e9e3d3") if locked else (HUDTheme.MINT if creative else HUDTheme.GOLD)
	var style: StyleBoxFlat = HUDTheme.panel(color, 12, 0, false)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", style)
	lock.visible = locked
	HUDTheme.set_display_text(price, price.text)
	price.add_theme_font_size_override("font_size", 21 if locked else 23)
	price.add_theme_color_override("font_color", HUDTheme.MUTED if locked else (HUDTheme.GREEN_DARK if creative else Color("4a3208")))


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
	elif simulate_notch or OS.get_cmdline_user_args().has("--simulate-notch"):
		# Visual QA only: iPhone landscape insets (47 pt sides, 21 pt home indicator).
		var points: float = size.y / 390.0
		minimum = Vector2(47.0 * points + 16.0, 10.0)
		maximum = size - Vector2(47.0 * points + 16.0, 21.0 * points + 10.0)
	_safe.position = minimum
	_safe.size = maximum - minimum
	if _catalog_panel != null:
		_catalog_panel.custom_minimum_size.x = clampf(_safe.size.x - 200.0, 700.0, 1200.0)
	_place_toast()
	_place_sculpt()
	_place_sheets()


func _number(value: int) -> String:
	var result: String = str(value)
	var position: int = result.length() - 3
	while position > 0:
		result = result.insert(position, ".")
		position -= 3
	return result


# --- Terrain sculpting (Địa hình) ----------------------------------------------------

func _build_sculpt() -> void:
	_sculpt_layer = Control.new()
	_sculpt_layer.name = "Sculpt"
	_sculpt_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sculpt_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe.add_child(_sculpt_layer)
	_sculpt_layer.resized.connect(_place_sculpt)
	# Bottom bar: the six tools, then undo and done.
	_sculpt_bar = PanelContainer.new()
	_sculpt_bar.name = "SculptBar"
	_sculpt_bar.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 30, 6))
	_sculpt_layer.add_child(_sculpt_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_sculpt_bar.add_child(row)
	for i: int in range(CitySculpt.TOOL_NAMES.size()):
		var tool: Button = _tile(_action_button(CitySculpt.TOOL_NAMES[i], "sculpt_tool_%d" % i, CitySculpt.TOOL_ICONS[i], "DockButton"))
		tool.custom_minimum_size.x = 112
		tool.add_theme_constant_override("icon_max_width", 34)
		_press_feedback(tool)
		var marker := Panel.new()
		marker.name = "Active"
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.GREEN, 3, 0, false))
		marker.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		marker.offset_left = -16
		marker.offset_right = 16
		marker.offset_top = 3
		marker.offset_bottom = 8
		marker.hide()
		tool.add_child(marker)
		row.add_child(tool)
		_sculpt_tools.append(tool)
	var divider := ColorRect.new()
	divider.color = HUDTheme.LINE
	divider.custom_minimum_size = Vector2(2, 56)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := Control.new()
	gap.custom_minimum_size.x = 4
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	row.add_child(divider)
	row.add_child(gap.duplicate())
	_sculpt_undo = _tile(_action_button("Hoàn tác", "sculpt_undo", "undo", "DockButton"))
	_sculpt_undo.custom_minimum_size.x = 112
	_press_feedback(_sculpt_undo)
	row.add_child(_sculpt_undo)
	_sculpt_undo_badge = PanelContainer.new()
	_sculpt_undo_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style: StyleBoxFlat = HUDTheme.panel(HUDTheme.GOLD, 14, 0, false)
	badge_style.content_margin_left = 8
	badge_style.content_margin_right = 8
	_sculpt_undo_badge.add_theme_stylebox_override("panel", badge_style)
	_sculpt_undo_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_sculpt_undo_badge.offset_left = -40
	_sculpt_undo_badge.offset_right = -10
	_sculpt_undo_badge.offset_top = 2
	_sculpt_undo_badge.offset_bottom = 30
	_sculpt_undo_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_sculpt_undo_count = HUDTheme.number("0", 21, Color("4a3208"))
	_sculpt_undo_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sculpt_undo_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sculpt_undo_badge.add_child(_sculpt_undo_count)
	_sculpt_undo.add_child(_sculpt_undo_badge)
	var done: Button = _tile(_action_button("Xong", "sculpt_done", "check", "PrimaryButton"))
	done.custom_minimum_size.x = 120
	done.add_theme_font_override("font", HUDTheme.heavy_font())
	_press_feedback(done)
	row.add_child(done)
	# Side card: brush size and strength, or the water level slider.
	_sculpt_card = PanelContainer.new()
	_sculpt_card.name = "SculptOptions"
	_sculpt_card.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 28, 12))
	_sculpt_layer.add_child(_sculpt_card)
	_sculpt_card.resized.connect(_place_sculpt)
	_sculpt_bar.resized.connect(_place_sculpt)
	var stack := VBoxContainer.new()
	_sculpt_card.add_child(stack)
	_sculpt_brush = VBoxContainer.new()
	_sculpt_brush.add_theme_constant_override("separation", 4)
	stack.add_child(_sculpt_brush)
	_sculpt_brush.add_child(_caption("Cỡ cọ"))
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 4)
	_sculpt_brush.add_child(sizes)
	for i: int in range(CitySculpt.RADII.size()):
		var size_button: Button = _round_action(["brush_s", "brush_m", "brush_l"][i], "sculpt_size_%d" % i, "Cọ " + CitySculpt.SIZE_NAMES[i].to_lower())
		size_button.add_theme_constant_override("icon_max_width", [18, 28, 40][i])
		_press_feedback(size_button)
		sizes.add_child(size_button)
		_sculpt_sizes.append(size_button)
	var strength_gap := Control.new()
	strength_gap.custom_minimum_size.y = 2
	_sculpt_brush.add_child(strength_gap)
	_sculpt_brush.add_child(_caption("Lực"))
	var strengths := HBoxContainer.new()
	strengths.add_theme_constant_override("separation", 4)
	_sculpt_brush.add_child(strengths)
	for i: int in range(CitySculpt.STRENGTH_NAMES.size()):
		var strength: Button = _action_button(CitySculpt.STRENGTH_NAMES[i], "sculpt_strength_%d" % i, ["strength_low", "strength_high"][i])
		strength.custom_minimum_size = Vector2(128, 84)
		strength.accessibility_name = "Lực " + CitySculpt.STRENGTH_NAMES[i].to_lower()
		_press_feedback(strength)
		strengths.add_child(strength)
		_sculpt_strengths.append(strength)
	_sculpt_water = HBoxContainer.new()
	_sculpt_water.add_theme_constant_override("separation", 10)
	stack.add_child(_sculpt_water)
	var rail := VBoxContainer.new()
	rail.add_theme_constant_override("separation", 2)
	_sculpt_water.add_child(rail)
	var up: Button = _round_action("plus", "sculpt_water_up", "Dâng nước")
	_press_feedback(up)
	rail.add_child(up)
	_water_slider = VSlider.new()
	_water_slider.custom_minimum_size = Vector2(84, 176)
	_water_slider.min_value = CityTerrain.MIN_WATER
	_water_slider.max_value = CityTerrain.MAX_WATER
	_water_slider.step = 0.01
	_water_slider.accessibility_name = "Mực nước"
	_water_slider.focus_mode = Control.FOCUS_ALL
	var track: StyleBoxFlat = HUDTheme.panel(Color("e3dccb"), 8, 0, false)
	track.content_margin_left = 7
	track.content_margin_right = 7
	var filled: StyleBoxFlat = HUDTheme.panel(HUDTheme.WATER, 8, 0, false)
	filled.content_margin_left = 7
	filled.content_margin_right = 7
	_water_slider.add_theme_stylebox_override("slider", track)
	_water_slider.add_theme_stylebox_override("grabber_area", filled)
	_water_slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	var grab := load("res://sprites/ui/slider_grab.svg") as Texture2D
	for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_water_slider.add_theme_icon_override(icon, grab)
	_water_slider.drag_started.connect(func() -> void: _water_dragging = true)
	_water_slider.drag_ended.connect(func(_changed: bool) -> void:
		_water_dragging = false
		water_level_requested.emit(_water_slider.value, true)
	)
	_water_slider.value_changed.connect(func(value: float) -> void:
		_show_water(value)
		water_level_requested.emit(value, not _water_dragging)
	)
	rail.add_child(_water_slider)
	# Gold notch on the track: the highest level that keeps every built cell dry.
	_water_mark = ColorRect.new()
	_water_mark.color = HUDTheme.GOLD
	_water_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water_mark.size = Vector2(34, 4)
	_water_mark.position.x = 25
	_water_mark.show_behind_parent = true
	_water_slider.add_child(_water_mark)
	_water_slider.resized.connect(func() -> void: _water_mark.position.y = _water_y(_safe_water) - 2.0)
	var down: Button = _round_action("minus", "sculpt_water_down", "Hạ nước")
	_press_feedback(down)
	rail.add_child(down)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sculpt_water.add_child(info)
	var wave: PanelContainer = HUDTheme.badge("wave", 56, HUDTheme.WATER)
	wave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	info.add_child(wave)
	info.add_child(HUDTheme.heading("Mực nước", 26))
	_water_value = HUDTheme.number("−0,30 m", 34, HUDTheme.WATER.darkened(0.35))
	info.add_child(_water_value)
	_water_safe = HUDTheme.label("", 21, HUDTheme.MUTED)
	_water_safe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_water_safe.custom_minimum_size.x = 212
	info.add_child(_water_safe)
	_sculpt_water.hide()
	_build_coach()
	_sculpt_layer.hide()


func _caption(text: String) -> Label:
	var caption: Label = HUDTheme.label(text.to_upper(), 21, HUDTheme.MUTED)
	caption.add_theme_font_override("font", HUDTheme.heavy_font())
	return caption


## Coach card for first-time sculpting: never takes touches, fades on its own.
func _build_coach() -> void:
	_coach = PanelContainer.new()
	_coach.name = "SculptCoach"
	_coach.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = HUDTheme.panel(Color(HUDTheme.INK, 0.88), 24, 0)
	style.content_margin_left = 12
	style.content_margin_right = 20
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_coach.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_coach.add_child(row)
	_coach_badge = HUDTheme.badge("terrain", 48, HUDTheme.GREEN)
	row.add_child(_coach_badge)
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 0)
	row.add_child(lines)
	_coach_title = HUDTheme.heading("Một ngón kéo để nặn đất", 23, HUDTheme.SURFACE)
	lines.add_child(_coach_title)
	lines.add_child(HUDTheme.label("Hai ngón: kéo, thu phóng, xoay · Vuốt lên/xuống để nghiêng", 21, Color(HUDTheme.SURFACE, 0.82)))
	_safe.add_child(_coach)
	_coach.resized.connect(_place_sculpt)
	_coach.hide()


func set_sculpt(enabled: bool) -> void:
	if enabled == _sculpting:
		return
	_sculpting = enabled
	if enabled:
		close_catalog()
		_hide_details()
		set_stats_visible(false)
		set_service_layer("")
		set_project_visible(false)
		set_growth_visible(false)
	_land.visible = not enabled and not _decorating
	_sync_toolbar()
	if _sculpt_tween != null:
		_sculpt_tween.kill()
	if enabled:
		_sculpt_layer.show()
	if _reduced_motion():
		_set_sculpt_slide(0.0 if enabled else 1.0)
		_sculpt_layer.visible = enabled
		return
	_sculpt_tween = create_tween()
	if enabled:
		_sculpt_tween.tween_method(_set_sculpt_slide, _sculpt_slide, 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		hide_coach()
		_sculpt_tween.tween_method(_set_sculpt_slide, _sculpt_slide, 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_sculpt_tween.tween_callback(_sculpt_layer.hide)


func _set_sculpt_slide(value: float) -> void:
	_sculpt_slide = value
	_place_sculpt()


## Tool, brush and water state from CitySculpt.
func update_sculpt(state: Dictionary) -> void:
	var tool: int = int(state.get("tool", 0))
	for i: int in range(_sculpt_tools.size()):
		_sculpt_tools[i].theme_type_variation = "DockActive" if i == tool else "DockButton"
		_sculpt_tools[i].get_node("Active").visible = i == tool
	for i: int in range(_sculpt_sizes.size()):
		_sculpt_sizes[i].theme_type_variation = "RoundActive" if i == int(state.get("size", 1)) else "RoundButton"
	for i: int in range(_sculpt_strengths.size()):
		_sculpt_strengths[i].theme_type_variation = "ChoiceActive" if i == int(state.get("strength", 0)) else "Button"
	var undo: int = int(state.get("undo", 0))
	_sculpt_undo.disabled = undo <= 0
	_sculpt_undo_badge.visible = undo > 0
	HUDTheme.set_display_text(_sculpt_undo_count, str(undo))
	var water: bool = tool == CitySculpt.Tool.LEVEL
	_sculpt_brush.visible = not water
	_sculpt_water.visible = water
	if not _water_dragging:
		_water_slider.set_value_no_signal(float(state.get("water", CityTerrain.DEFAULT_WATER)))
	_show_water(_water_slider.value)
	var safe: float = float(state.get("safe_water", CityTerrain.MAX_WATER))
	_safe_water = safe
	_water_safe.text = "Cao nhất %s\ngiữ khô nhà, đường" % _metres(safe)
	_water_mark.position.y = _water_y(safe) - 2.0
	_water_mark.visible = safe < CityTerrain.MAX_WATER - 0.005
	_sculpt_card.reset_size()
	_place_sculpt()


## Slider y (local) of a water level, matching how VSlider places its grabber.
func _water_y(value: float) -> float:
	var grab: float = float(_water_slider.get_theme_icon("grabber").get_height())
	var ratio: float = inverse_lerp(_water_slider.min_value, _water_slider.max_value, value)
	return (1.0 - ratio) * (_water_slider.size.y - grab) + grab / 2.0


func _show_water(value: float) -> void:
	HUDTheme.set_display_text(_water_value, _metres(value))


static func _metres(value: float) -> String:
	var text: String = "%.2f\u00a0m" % absf(value)
	return ("−" if value < -0.005 else ("+" if value > 0.005 else "")) + text.replace(".", ",")


func show_coach() -> void:
	if _coach_tween != null:
		_coach_tween.kill()
	_coach_title.text = "Một ngón vẽ cây và hoa" if _decorating else "Một ngón kéo để nặn đất"
	(_coach_badge.get_child(0).get_child(0) as TextureRect).texture = load("res://sprites/ui/%s.svg" % ("tree" if _decorating else "terrain")) as Texture2D
	_coach.show()
	_coach.modulate.a = 0.0 if not _reduced_motion() else 1.0
	_place_sculpt()
	_coach_tween = create_tween()
	if not _reduced_motion():
		_coach_tween.tween_property(_coach, "modulate:a", 1.0, 0.3)
	_coach_tween.tween_interval(7.0)
	_coach_tween.tween_callback(hide_coach)


func hide_coach() -> void:
	if _coach == null or not _coach.visible:
		return
	if _coach_tween != null:
		_coach_tween.kill()
	if _reduced_motion():
		_coach.hide()
		return
	_coach_tween = create_tween()
	_coach_tween.tween_property(_coach, "modulate:a", 0.0, 0.35)
	_coach_tween.tween_callback(_coach.hide)


func _place_sculpt() -> void:
	if _sculpt_layer == null:
		return
	_place_brush_layer(_sculpt_layer, _sculpt_bar, _sculpt_card, _sculpt_slide)
	if _decor_layer != null:
		_place_brush_layer(_decor_layer, _decor_bar, _decor_card, _decor_slide)
	_coach.size = _coach.get_combined_minimum_size()
	_coach.position = Vector2(roundf((_safe.size.x - _coach.size.x) / 2.0), 100.0)


## Tool bar centred at the bottom, options card at the left above it; both slide in.
func _place_brush_layer(layer: Control, bar: PanelContainer, card: PanelContainer, slide: float) -> void:
	var area: Vector2 = layer.size
	bar.size = bar.get_combined_minimum_size()
	var bar_size: Vector2 = bar.size
	bar.position = Vector2(roundf((area.x - bar_size.x) / 2.0), area.y - bar_size.y + slide * (bar_size.y + 40.0))
	bar.modulate.a = clampf(1.0 - slide * 1.4, 0.0, 1.0)
	card.size = card.get_combined_minimum_size()
	var card_size: Vector2 = card.size
	var top: float = maxf(96.0, area.y - bar_size.y - 14.0 - card_size.y)
	card.position = Vector2(-slide * (card_size.x + 40.0), top)
	card.modulate.a = clampf(1.0 - slide * 1.4, 0.0, 1.0)


## Buttons sink a little under the finger, spring back and click softly.
func _press_feedback(button: Button) -> void:
	if button.has_meta("press_feedback"):
		return
	button.set_meta("press_feedback", true)
	button.resized.connect(func() -> void: button.pivot_offset = button.size / 2.0)
	button.button_down.connect(func() -> void:
		if _reduced_motion():
			return
		button.pivot_offset = button.size / 2.0
		create_tween().tween_property(button, "scale", Vector2(0.93, 0.93), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	button.button_up.connect(func() -> void:
		if _reduced_motion():
			button.scale = Vector2.ONE
			return
		create_tween().tween_property(button, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	button.pressed.connect(func() -> void: Audio.ui_click(1.0 if button.theme_type_variation != "PrimaryButton" else 0.85))


## Every button in a subtree gets the same press feel.
func _polish(node: Node) -> void:
	if node is Button:
		_press_feedback(node)
	for child: Node in node.get_children():
		_polish(child)


## Panels ease in when they appear: a quick fade with a slight grow from 96%.
func _reveal_on_show(panel: Control) -> void:
	panel.visibility_changed.connect(func() -> void:
		if not panel.is_visible_in_tree() or _reduced_motion():
			panel.modulate.a = 1.0
			panel.scale = Vector2.ONE
			return
		panel.pivot_offset = Vector2(panel.size.x / 2.0, panel.size.y)
		panel.modulate.a = 0.0
		panel.scale = Vector2(0.96, 0.96)
		var tween: Tween = panel.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(panel, "modulate:a", 1.0, 0.18)
		tween.tween_property(panel, "scale", Vector2.ONE, 0.24)
	)


func _setting_toggle(text: String, action: String) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = text
	toggle.custom_minimum_size = Vector2(0, 84)
	toggle.add_theme_font_size_override("font_size", 25)
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.toggled.connect(func(_enabled: bool) -> void: action_requested.emit(action))
	return toggle


## Green underline on the chosen tool of a brush bar.
func _active_marker(button: Button) -> void:
	var marker := Panel.new()
	marker.name = "Active"
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.GREEN, 3, 0, false))
	marker.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	marker.offset_left = -16
	marker.offset_right = 16
	marker.offset_top = 3
	marker.offset_bottom = 8
	marker.hide()
	button.add_child(marker)


func _divider() -> HBoxContainer:
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	var line := ColorRect.new()
	line.color = HUDTheme.LINE
	line.custom_minimum_size = Vector2(2, 56)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(Control.new())
	box.add_child(line)
	box.add_child(Control.new())
	for child: Control in box.get_children():
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


static func _slider_look(slider: Range, tint: Color) -> void:
	var track: StyleBoxFlat = HUDTheme.panel(Color("e3dccb"), 8, 0, false)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	var filled: StyleBoxFlat = HUDTheme.panel(tint, 8, 0, false)
	filled.content_margin_top = 7
	filled.content_margin_bottom = 7
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	var grab := load("res://sprites/ui/slider_knob.svg") as Texture2D
	for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(icon, grab)


# --- Trees and gardens (Cây cối) ------------------------------------------------------

func _build_decor() -> void:
	_decor_layer = Control.new()
	_decor_layer.name = "Decor"
	_decor_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_decor_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe.add_child(_decor_layer)
	_decor_layer.resized.connect(_place_sculpt)
	_decor_bar = PanelContainer.new()
	_decor_bar.name = "DecorBar"
	_decor_bar.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 30, 6))
	_decor_layer.add_child(_decor_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_decor_bar.add_child(row)
	for i: int in range(CityDecorations.BRUSH_NAMES.size()):
		var brush: Button = _tile(_action_button(CityDecorations.BRUSH_NAMES[i], "decor_brush_%d" % i, CityDecorations.BRUSH_ICONS[i], "DockButton"))
		brush.custom_minimum_size.x = 112
		brush.add_theme_constant_override("icon_max_width", 34)
		_active_marker(brush)
		row.add_child(brush)
		_decor_brushes.append(brush)
	row.add_child(_divider())
	_decor_undo = _tile(_action_button("Hoàn tác", "decor_undo", "undo", "DockButton"))
	_decor_undo.custom_minimum_size.x = 112
	row.add_child(_decor_undo)
	_decor_undo_badge = PanelContainer.new()
	_decor_undo_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style: StyleBoxFlat = HUDTheme.panel(HUDTheme.GOLD, 14, 0, false)
	badge_style.content_margin_left = 8
	badge_style.content_margin_right = 8
	_decor_undo_badge.add_theme_stylebox_override("panel", badge_style)
	_decor_undo_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_decor_undo_badge.offset_left = -40
	_decor_undo_badge.offset_right = -10
	_decor_undo_badge.offset_top = 2
	_decor_undo_badge.offset_bottom = 30
	_decor_undo_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_decor_undo_count = HUDTheme.number("0", 21, Color("4a3208"))
	_decor_undo_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_decor_undo_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_decor_undo_badge.add_child(_decor_undo_count)
	_decor_undo.add_child(_decor_undo_badge)
	var done: Button = _tile(_action_button("Xong", "decor_done", "check", "PrimaryButton"))
	done.custom_minimum_size.x = 120
	done.add_theme_font_override("font", HUDTheme.heavy_font())
	row.add_child(done)
	_decor_card = PanelContainer.new()
	_decor_card.name = "DecorOptions"
	_decor_card.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 28, 12))
	_decor_layer.add_child(_decor_card)
	_decor_card.resized.connect(_place_sculpt)
	_decor_bar.resized.connect(_place_sculpt)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	_decor_card.add_child(stack)
	_decor_size_box = VBoxContainer.new()
	_decor_size_box.add_theme_constant_override("separation", 4)
	stack.add_child(_decor_size_box)
	_decor_size_box.add_child(_caption("Cỡ cọ"))
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 4)
	_decor_size_box.add_child(sizes)
	for i: int in range(CityDecorations.RADII.size()):
		var size_button: Button = _round_action(["brush_s", "brush_m", "brush_l"][i], "decor_size_%d" % i, "Cọ " + CityDecorations.SIZE_NAMES[i].to_lower())
		size_button.add_theme_constant_override("icon_max_width", [18, 28, 40][i])
		sizes.add_child(size_button)
		_decor_sizes.append(size_button)
	stack.add_child(_caption("Mật độ"))
	var densities := HBoxContainer.new()
	densities.add_theme_constant_override("separation", 4)
	stack.add_child(densities)
	for i: int in range(CityDecorations.DENSITY_NAMES.size()):
		var density: Button = _action_button(CityDecorations.DENSITY_NAMES[i], "decor_density_%d" % i, ["strength_low", "strength_high"][i])
		density.custom_minimum_size = Vector2(128, 84)
		density.accessibility_name = "Mật độ " + CityDecorations.DENSITY_NAMES[i].to_lower()
		densities.add_child(density)
		_decor_densities.append(density)
	_decor_count = HUDTheme.label("", 21, HUDTheme.MUTED)
	_decor_count.custom_minimum_size.x = 256
	_decor_count.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_decor_count)
	_decor_layer.hide()


func set_decor(enabled: bool) -> void:
	if enabled == _decorating:
		return
	_decorating = enabled
	if enabled:
		close_catalog()
		_hide_details()
		set_stats_visible(false)
		set_service_layer("")
		set_project_visible(false)
		set_growth_visible(false)
	_land.visible = not enabled and not _sculpting
	_sync_toolbar()
	if _decor_tween != null:
		_decor_tween.kill()
	if enabled:
		_decor_layer.show()
	if _reduced_motion():
		_set_decor_slide(0.0 if enabled else 1.0)
		_decor_layer.visible = enabled
		if not enabled:
			hide_coach()
		return
	_decor_tween = create_tween()
	if enabled:
		_decor_tween.tween_method(_set_decor_slide, _decor_slide, 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		hide_coach()
		_decor_tween.tween_method(_set_decor_slide, _decor_slide, 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_decor_tween.tween_callback(_decor_layer.hide)


func _set_decor_slide(value: float) -> void:
	_decor_slide = value
	_place_sculpt()


## Brush, size, density, undo and count from CityDecorations.
func update_decor(state: Dictionary) -> void:
	var brush: int = int(state.get("brush", 0))
	for i: int in range(_decor_brushes.size()):
		_decor_brushes[i].theme_type_variation = "DockActive" if i == brush else "DockButton"
		_decor_brushes[i].get_node("Active").visible = i == brush
	for i: int in range(_decor_sizes.size()):
		_decor_sizes[i].theme_type_variation = "RoundActive" if i == int(state.get("size", 1)) else "RoundButton"
	for i: int in range(_decor_densities.size()):
		_decor_densities[i].theme_type_variation = "ChoiceActive" if i == int(state.get("density", 1)) else "Button"
	_decor_size_box.visible = brush in [CityDecorations.Brush.FOREST, CityDecorations.Brush.FLOWERS, CityDecorations.Brush.ERASE]
	var undo: int = int(state.get("undo", 0))
	_decor_undo.disabled = undo <= 0
	_decor_undo_badge.visible = undo > 0
	HUDTheme.set_display_text(_decor_undo_count, str(undo))
	var amount: int = int(state.get("count", 0))
	_decor_count.text = "%s / %s cây, hoa\nMiễn phí · chỉ để trang trí" % [_number(amount), _number(CityDecorations.CAP)]
	if amount >= CityDecorations.CAP:
		_decor_count.text = "Đã đủ %s cây, hoa\nXóa bớt để trồng thêm" % _number(CityDecorations.CAP)
	_decor_card.reset_size()
	_place_sculpt()


# --- Stats (Thống kê) -----------------------------------------------------------------

func _build_stats() -> void:
	_stats_panel = PanelContainer.new()
	_stats_panel.name = "Stats"
	_stats_panel.add_theme_stylebox_override("panel", _side_card())
	_safe.add_child(_stats_panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	_stats_panel.add_child(rows)
	rows.add_child(_panel_heading("Thống kê", "close", func() -> void: action_requested.emit("stats_close"), "Đóng thống kê"))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	rows.add_child(columns)
	var charts := VBoxContainer.new()
	charts.add_theme_constant_override("separation", 8)
	charts.custom_minimum_size.x = 440
	columns.add_child(charts)
	var looks: Array = [["Cư dân", "people", HUDTheme.WATER], ["Ngân sách", "coins", HUDTheme.GOLD], ["Hài lòng", "smile", Color("e58a7e")]]
	for look: Array in looks:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE_DIM, 18, 8, false))
		charts.add_child(card)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		card.add_child(line)
		line.add_child(HUDTheme.badge(str(look[1]), 46, look[2]))
		var copy := VBoxContainer.new()
		copy.add_theme_constant_override("separation", -2)
		copy.custom_minimum_size.x = 124
		copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		copy.add_child(HUDTheme.label(str(look[0]), 21, HUDTheme.MUTED))
		var value: Label = HUDTheme.number("0", 30)
		copy.add_child(value)
		line.add_child(copy)
		var chart := CityStats.Chart.new()
		chart.tint = (look[2] as Color).darkened(0.1)
		chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if str(look[0]) == "Hài lòng":
			chart.fixed_max = 100.0
		line.add_child(chart)
		_stats_values.append(value)
		_stats_charts.append(chart)
	var needs := VBoxContainer.new()
	needs.add_theme_constant_override("separation", 6)
	needs.custom_minimum_size.x = 380
	columns.add_child(needs)
	needs.add_child(_caption("Nhu cầu hiện tại"))
	_stats_need = HUDTheme.heading("", 23, HUDTheme.GREEN_DARK)
	_stats_need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_need.custom_minimum_size.x = 380
	needs.add_child(_stats_need)
	for i: int in range(5):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		needs.add_child(line)
		var icon: TextureRect = HUDTheme.icon_rect("home", 26, HUDTheme.MUTED)
		line.add_child(icon)
		var name_label: Label = HUDTheme.label("", 22)
		name_label.custom_minimum_size.x = 104
		line.add_child(name_label)
		var meter := CityStats.Meter.new()
		meter.custom_minimum_size.x = 72
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(meter)
		var note: Label = HUDTheme.label("", 21, HUDTheme.MUTED)
		note.custom_minimum_size.x = 140
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(note)
		_stats_rows.append({"icon": icon, "name": name_label, "meter": meter, "note": note})
	_stats_budget = HUDTheme.label("", 22, HUDTheme.INK)
	_stats_budget.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_budget.custom_minimum_size.x = 380
	needs.add_child(_stats_budget)
	_stats_note = HUDTheme.label("Mỗi điểm là một kỳ 10 giây · lưu cùng thành phố", 21, HUDTheme.MUTED)
	rows.add_child(_stats_note)
	_stats_panel.resized.connect(_place_sheets)
	_stats_panel.hide()


func stats_visible() -> bool:
	return _stats_panel != null and _stats_panel.visible


func set_stats_visible(enabled: bool) -> void:
	if _stats_panel == null or _stats_panel.visible == enabled:
		return
	if enabled:
		set_growth_visible(false)
		set_project_visible(false)
		set_service_layer("")
		close_catalog()
		_metrics_panel.hide()
	_stats_panel.visible = enabled
	_place_sheets()
	_sync_toolbar()


func update_stats(map: DataMap, economy: CityEconomy) -> void:
	if _stats_panel == null:
		return
	var net: int = economy.revenue(map.population) - economy.upkeep
	var texts: Array[String] = [_number(map.population), "Miễn phí" if map.is_creative() else "$" + _number(map.cash), "%d%%" % economy.happiness]
	for i: int in range(_stats_values.size()):
		HUDTheme.set_display_text(_stats_values[i], texts[i])
		_stats_charts[i].set_values(CityStats.series(map, i))
	_stats_need.text = economy.need(map)
	var calm: bool = _stats_need.text.begins_with("Dịch vụ cơ bản")
	_stats_need.add_theme_color_override("font_color", HUDTheme.GREEN_DARK if calm else HUDTheme.RED.darkened(0.1))
	var rows: Array[Dictionary] = CityStats.needs(map, economy)
	for i: int in range(mini(rows.size(), _stats_rows.size())):
		var row: Dictionary = rows[i]
		var view: Dictionary = _stats_rows[i]
		(view.icon as TextureRect).texture = load("res://sprites/ui/%s.svg" % str(row.icon)) as Texture2D
		(view.icon as TextureRect).modulate = row.color
		(view.name as Label).text = str(row.name)
		var limit: int = int(row.limit)
		var ratio: float = 0.0 if limit <= 0 else float(row.value) / float(limit)
		var short: bool = limit > 0 and ratio < 0.999 and i in [1, 2]
		(view.meter as CityStats.Meter).show_ratio(ratio if limit > 0 else (1.0 if int(row.value) > 0 else 0.0), HUDTheme.RED if short else (row.color as Color))
		(view.note as Label).text = str(row.note)
	_stats_budget.text = "Mỗi kỳ: thu $%s · chi $%s · %s$%s" % [_number(economy.revenue(map.population)), _number(economy.upkeep), "+" if net >= 0 else "−", _number(absi(net))]
	if map.is_creative():
		_stats_budget.text = "Xây tự do: không tính thu chi"
	_stats_note.text = "Mỗi điểm là một kỳ 10 giây · %d kỳ gần nhất · lưu cùng thành phố" % CityStats.samples(map)


## Sheets centred under the header; the photo controls follow the safe area.
func _place_sheets() -> void:
	if _safe == null:
		return
	if _stats_panel != null:
		_stats_panel.size = _stats_panel.get_combined_minimum_size()
		_stats_panel.position = Vector2(maxf(0.0, roundf((_safe.size.x - _stats_panel.size.x) / 2.0)), 96.0)
	if _photo_layer != null:
		_photo_layer.position = _safe.position
		_photo_layer.size = _safe.size


# --- Photo mode (Chụp ảnh) ------------------------------------------------------------

func _build_photo() -> void:
	_photo_layer = Control.new()
	_photo_layer.name = "Photo"
	_photo_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_photo_layer)
	var leave: Button = _round_action("close", "photo_exit", "Thoát chụp ảnh")
	leave.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	leave.offset_left = -84
	leave.offset_bottom = 84
	_photo_layer.add_child(leave)
	_photo_hint = PanelContainer.new()
	_photo_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_style: StyleBoxFlat = HUDTheme.panel(Color(HUDTheme.INK, 0.8), 22, 0)
	hint_style.content_margin_left = 18
	hint_style.content_margin_right = 18
	hint_style.content_margin_top = 8
	hint_style.content_margin_bottom = 8
	_photo_hint.add_theme_stylebox_override("panel", hint_style)
	_photo_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_photo_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_photo_hint.offset_top = 14
	_photo_hint.add_child(HUDTheme.label("Một ngón kéo · Hai ngón xoay, nghiêng, thu phóng", 21, HUDTheme.SURFACE))
	_photo_layer.add_child(_photo_hint)
	var bottom := CenterContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_photo_layer.add_child(bottom)
	_photo_bar = PanelContainer.new()
	_photo_bar.name = "PhotoBar"
	_photo_bar.add_theme_stylebox_override("panel", HUDTheme.panel(Color(HUDTheme.SURFACE, 0.94), 34, 8))
	bottom.add_child(_photo_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_photo_bar.add_child(row)
	_photo_sky = HBoxContainer.new()
	_photo_sky.add_theme_constant_override("separation", 6)
	row.add_child(_photo_sky)
	var clock := HBoxContainer.new()
	clock.add_theme_constant_override("separation", 8)
	_photo_sky.add_child(clock)
	clock.add_child(HUDTheme.icon_rect("sun", 30, HUDTheme.GOLD))
	_photo_hour = HSlider.new()
	_photo_hour.custom_minimum_size = Vector2(300, 84)
	_photo_hour.min_value = 0.0
	_photo_hour.max_value = 24.0
	_photo_hour.step = 0.25
	_photo_hour.accessibility_name = "Giờ trong ngày"
	_slider_look(_photo_hour, HUDTheme.GOLD)
	for icon: String in ["grabber", "grabber_highlight"]:
		_photo_hour.add_theme_icon_override(icon, load("res://sprites/ui/slider_sun.svg") as Texture2D)
	_photo_hour.value_changed.connect(func(hour: float) -> void:
		_photo_time.text = _clock(hour)
		photo_hour_requested.emit(hour)
	)
	clock.add_child(_photo_hour)
	_photo_time = HUDTheme.number("12:00", 28, HUDTheme.INK)
	_photo_time.custom_minimum_size.x = 84
	_photo_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_child(_photo_time)
	_photo_sky.add_child(_divider())
	for look: Array in [["clear", "Nắng", "sun"], ["cloudy", "Mây", "cloud"], ["rain", "Mưa", "rain"]]:
		var chip: Button = _tile(_action_button(str(look[1]), "photo_weather_" + str(look[0]), str(look[2]), "DockButton"))
		chip.custom_minimum_size.x = 96
		_photo_weather[str(look[0])] = chip
		_photo_sky.add_child(chip)
	_photo_sky.add_child(_divider())
	var shutter: Button = _action_button("Chụp", "photo_capture", "camera", "PrimaryButton")
	shutter.custom_minimum_size = Vector2(168, 84)
	shutter.add_theme_font_size_override("font_size", 26)
	shutter.add_theme_constant_override("icon_max_width", 34)
	row.add_child(shutter)
	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_flash)
	_flash.hide()
	_photo_layer.hide()


func is_photo() -> bool:
	return _photo


## Photo mode: every HUD panel fades away; only the photo controls stay. `sky` is the
## daylight state ({hour, weather}) or empty when the sky has no time-of-day yet.
func set_photo(enabled: bool, sky: Dictionary = {}) -> void:
	if enabled == _photo:
		return
	if enabled:
		set_scenic(false)
		close_catalog()
		_hide_details()
		set_stats_visible(false)
		set_service_layer("")
		set_project_visible(false)
		set_growth_visible(false)
	_photo = enabled
	if _photo_tween != null:
		_photo_tween.kill()
	_photo_sky.visible = not sky.is_empty()
	if not sky.is_empty():
		_photo_hour.set_value_no_signal(float(sky.get("hour", 12.0)))
		_photo_time.text = _clock(_photo_hour.value)
		set_photo_weather(str(sky.get("weather", "clear")))
	_sync_toolbar()
	_place_sheets()
	if enabled:
		_photo_layer.show()
		_photo_hint.show()
		_photo_hint.modulate.a = 1.0
		if _reduced_motion():
			_safe.hide()
			_photo_layer.modulate.a = 1.0
			return
		_photo_layer.modulate.a = 0.0
		_photo_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_photo_tween.tween_property(_safe, "modulate:a", 0.0, 0.22)
		_photo_tween.tween_callback(_safe.hide)
		_photo_tween.tween_property(_photo_layer, "modulate:a", 1.0, 0.2)
		_photo_tween.tween_interval(3.5)
		_photo_tween.tween_property(_photo_hint, "modulate:a", 0.0, 0.4)
		_photo_tween.tween_callback(_photo_hint.hide)
	else:
		_photo_layer.hide()
		_photo_hint.modulate.a = 1.0
		_safe.show()
		_flash.hide()
		if _reduced_motion():
			_safe.modulate.a = 1.0
			return
		_photo_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_photo_tween.tween_property(_safe, "modulate:a", 1.0, 0.22)


func set_photo_weather(kind: String) -> void:
	for id: String in _photo_weather:
		_photo_weather[id].theme_type_variation = "DockActive" if id == kind else "DockButton"


## Hide the photo controls for a clean capture (and bring them back).
func set_photo_controls(visible_now: bool) -> void:
	_photo_layer.visible = visible_now and _photo
	if not visible_now:
		_toast_advancing = true
		_toast.hide()
		_toast_advancing = false


## Camera-shutter flash over the whole screen.
func flash() -> void:
	if _reduced_motion():
		return
	_flash.show()
	_flash.color = Color(1, 1, 1, 0.75)
	var tween: Tween = _flash.create_tween()
	tween.tween_property(_flash, "color:a", 0.0, 0.35).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_flash.hide)


static func _clock(hour: float) -> String:
	var minutes: int = roundi(fposmod(hour, 24.0) * 60.0) % 1440
	return "%02d:%02d" % [minutes / 60, minutes % 60]


# --- Settings (Cài đặt) ---------------------------------------------------------------

func _build_settings() -> void:
	_settings_overlay = PanelContainer.new()
	_settings_overlay.name = "Settings"
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_theme_stylebox_override("panel", _scrim(0.35, 0.7))
	_root.add_child(_settings_overlay)
	var center := CenterContainer.new()
	_settings_overlay.add_child(center)
	_settings_card = PanelContainer.new()
	_settings_card.add_theme_stylebox_override("panel", HUDTheme.panel(HUDTheme.SURFACE, 32, 22))
	center.add_child(_settings_card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	_settings_card.add_child(rows)
	rows.add_child(_panel_heading("Cài đặt", "close", func() -> void: action_requested.emit("settings_close"), "Đóng cài đặt"))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	rows.add_child(columns)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size.x = 400
	columns.add_child(left)
	left.add_child(_caption("Chung"))
	for toggle: CheckButton in [_sound_toggle, _motion_toggle, _auto_cycle_toggle]:
		left.add_child(toggle)
	_auto_cycle_note = HUDTheme.label("", 21, HUDTheme.MUTED)
	_auto_cycle_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_auto_cycle_note.custom_minimum_size.x = 400
	left.add_child(_auto_cycle_note)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.custom_minimum_size.x = 440
	columns.add_child(right)
	right.add_child(_caption("Âm lượng"))
	var effects: Array = _volume_row(right, "Hiệu ứng", "effects")
	_effects_slider = effects[0]
	_effects_value = effects[1]
	var ambience: Array = _volume_row(right, "Âm nền", "ambience")
	_ambience_slider = ambience[0]
	_ambience_value = ambience[1]
	right.add_child(_caption("Đồ họa"))
	var quality := HBoxContainer.new()
	quality.add_theme_constant_override("separation", 8)
	right.add_child(quality)
	for look: Array in [["Đẹp", "sparkle"], ["Tiết kiệm pin", "battery"]]:
		var choice: Button = _action_button(str(look[0]), "quality_%d" % _quality_buttons.size(), str(look[1]))
		choice.custom_minimum_size = Vector2(0, 84)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quality.add_child(choice)
		_quality_buttons.append(choice)
	var note: Label = HUDTheme.label("Tiết kiệm pin: tắt bóng đổ, giảm độ nét 3D, 30 hình/giây.", 21, HUDTheme.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 440
	right.add_child(note)
	_settings_overlay.hide()


func _volume_row(parent: VBoxContainer, title: String, channel: String) -> Array:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	parent.add_child(line)
	line.add_child(HUDTheme.icon_rect("volume", 28, HUDTheme.GREEN))
	var name_label: Label = HUDTheme.label(title, 23)
	name_label.custom_minimum_size.x = 110
	line.add_child(name_label)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(200, 84)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = 1.0
	slider.accessibility_name = title
	_slider_look(slider, HUDTheme.GREEN)
	line.add_child(slider)
	var value: Label = HUDTheme.number("100%", 25, HUDTheme.GREEN_DARK)
	value.custom_minimum_size.x = 76
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(value)
	var dragging: Array[bool] = [false]
	slider.drag_started.connect(func() -> void: dragging[0] = true)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		dragging[0] = false
		volume_requested.emit(channel, slider.value, true)
	)
	slider.value_changed.connect(func(amount: float) -> void:
		HUDTheme.set_display_text(value, "%d%%" % roundi(amount * 100.0))
		volume_requested.emit(channel, amount, not dragging[0])
	)
	return [slider, value]


func settings_visible() -> bool:
	return _settings_overlay != null and _settings_overlay.visible


func set_settings_visible(enabled: bool) -> void:
	if _settings_overlay != null:
		_settings_overlay.visible = enabled


## Show stored settings without emitting actions.
func sync_settings(state: Dictionary) -> void:
	_auto_cycle_toggle.set_pressed_no_signal(bool(state.get("auto_cycle", true)))
	var daylight: bool = bool(state.get("daylight", false))
	_auto_cycle_toggle.disabled = not daylight
	_auto_cycle_note.text = "Trời tự chuyển sáng, chiều, tối theo thời gian chơi." if daylight else "Có khi bản đồ có bầu trời ngày đêm."
	for pair: Array in [[_effects_slider, _effects_value, "effects"], [_ambience_slider, _ambience_value, "ambience"]]:
		var amount: float = float(state.get(pair[2], 1.0))
		(pair[0] as HSlider).set_value_no_signal(amount)
		HUDTheme.set_display_text(pair[1], "%d%%" % roundi(amount * 100.0))
	var quality: int = int(state.get("quality", 0))
	for i: int in range(_quality_buttons.size()):
		_quality_buttons[i].theme_type_variation = "ChoiceActive" if i == quality else "Button"
