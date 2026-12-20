class_name CityGrowthPanel
extends PanelContainer

signal choice_requested(kind: String)

var names: Dictionary = {}
var choices: Array[Dictionary] = []
var buttons: Dictionary[String, Button] = {}


func _ready() -> void:
	position = Vector2(0, 96)
	custom_minimum_size.x = 580
	var style: StyleBoxFlat = HUDTheme.panel(HUDTheme.SURFACE, 26, 18)
	style.content_margin_top = 8
	style.content_margin_right = 10
	add_theme_stylebox_override("panel", style)
	var rows := VBoxContainer.new()
	add_child(rows)
	var heading := HBoxContainer.new()
	rows.add_child(heading)
	var title: Label = HUDTheme.heading("Phát triển khu phố", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(title)
	var close: Button = HUDTheme.round_button("close", "Đóng")
	close.custom_minimum_size = Vector2(84, 84)
	close.pressed.connect(func() -> void: choice_requested.emit("close"))
	heading.add_child(close)
	for kind: String in ["build", "upgrade", "land"]:
		var button: Button = HUDTheme.button("", {"build": "home", "upgrade": "upgrade", "land": "land"}[kind], "CardButton")
		button.custom_minimum_size = Vector2(552, 112)
		button.add_theme_font_size_override("font_size", 21)
		button.add_theme_constant_override("icon_max_width", 30)
		button.add_theme_constant_override("h_separation", 14)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(func() -> void: choice_requested.emit(kind))
		buttons[kind] = button
		rows.add_child(button)
	var note: Label = HUDTheme.label("Chọn để xem trước · Chỉ mua sau xác nhận", 21, HUDTheme.MUTED)
	rows.add_child(note)
	hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		choice_requested.emit("close")
		get_viewport().set_input_as_handled()


func update_options(options: Array[Dictionary]) -> void:
	choices = options.duplicate(true)
	var visible_kinds: Array[String] = []
	for option: Dictionary in choices:
		var kind: String = option.kind
		visible_kinds.append(kind)
		var button: Button = buttons[kind]
		var price: String = "$%d" % int(option.cost)
		match kind:
			"build":
				button.text = "Xem xây thêm · %s\n%s · +%d chỗ\nThêm $%d vận hành/kỳ · Dùng 1 ô" % [price, names.get(option.target_id, option.target_id), option.added_capacity, option.added_upkeep]
			"upgrade":
				button.text = "Xem nâng cấp · %s\n%s → %s · +%d chỗ\nThêm $%d vận hành/kỳ · Giữ ô cũ" % [price, names.get(option.source_id, option.source_id), names.get(option.target_id, option.target_id), option.added_capacity, option.added_upkeep]
			"land":
				button.text = "Xem mở đất · %s\n%d×%d → %d×%d · +%d ô\nĐất trống, cần xây thêm đường và nhà" % [price, option.old_size, option.old_size, option.new_size, option.new_size, option.added_cells]
	for kind: String in buttons:
		buttons[kind].visible = visible_kinds.has(kind)
	size = Vector2.ZERO
