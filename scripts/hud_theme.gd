class_name HUDTheme
extends RefCounted

const INK := Color("203b31")
const MUTED := Color("62746a")
const GREEN := Color("276c50")
const SURFACE := Color("fcfbf5")
const RED := Color("a43c36")


static func panel(color: Color = SURFACE, radius: int = 20, padding: int = 16, elevated: bool = true) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	if elevated:
		style.shadow_color = Color(0.04, 0.12, 0.08, 0.14)
		style.shadow_size = 12
		style.shadow_offset = Vector2(0, 4)
	return style


static func make() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 22
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", panel())
	theme.set_constant("separation", "HBoxContainer", 12)
	theme.set_constant("separation", "VBoxContainer", 8)
	for type: String in ["Button", "PrimaryButton", "DockButton", "CardButton", "DangerButton"]:
		if type != "Button":
			theme.set_type_variation(type, "Button")
		var primary: bool = type == "PrimaryButton" or type == "DangerButton"
		var base: Color = RED if type == "DangerButton" else GREEN
		theme.set_stylebox("normal", type, panel(base if primary else SURFACE, 16, 12, false))
		theme.set_stylebox("hover", type, panel(base.lightened(0.08) if primary else Color("edf1e7"), 16, 12, false))
		var pressed: StyleBoxFlat = panel(base.darkened(0.08) if primary else Color("dfeddf"), 16, 12, false)
		pressed.border_color = GREEN
		pressed.set_border_width_all(2 if type in ["CardButton", "DockButton"] else 0)
		theme.set_stylebox("pressed", type, pressed)
		var focus: StyleBoxFlat = StyleBoxFlat.new()
		focus.bg_color = Color(0, 0, 0, 0)
		focus.border_color = GREEN
		focus.set_border_width_all(3)
		focus.set_corner_radius_all(18)
		theme.set_stylebox("focus", type, focus)
		theme.set_stylebox("disabled", type, panel(Color("e5e8df"), 16, 12, false))
		theme.set_color("font_color", type, Color.WHITE if primary else INK)
		theme.set_color("font_hover_color", type, Color.WHITE if primary else INK)
		theme.set_color("font_pressed_color", type, Color.WHITE if primary else GREEN)
		theme.set_color("font_disabled_color", type, Color("7d887d"))
		theme.set_color("icon_normal_color", type, Color.WHITE if primary else GREEN)
		theme.set_color("icon_hover_color", type, Color.WHITE if primary else GREEN)
		theme.set_color("icon_pressed_color", type, Color.WHITE if primary else GREEN)
		theme.set_constant("h_separation", type, 8)
		theme.set_font_size("font_size", type, 22)
	theme.set_stylebox("background", "ProgressBar", panel(Color("e2e9dc"), 3, 0, false))
	theme.set_stylebox("fill", "ProgressBar", panel(GREEN, 3, 0, false))
	theme.set_stylebox("panel", "AcceptDialog", panel(SURFACE, 20, 20))
	return theme


static func label(text: String, size: int, color: Color = INK) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func button(text: String, icon_name: String = "", variation: String = "Button") -> Button:
	var result := Button.new()
	result.text = text
	result.theme_type_variation = variation
	result.custom_minimum_size = Vector2(104, 84)
	result.focus_mode = Control.FOCUS_ALL
	if not icon_name.is_empty():
		result.icon = load("res://sprites/ui/%s.svg" % icon_name) as Texture2D
		result.add_theme_constant_override("icon_max_width", 24)
		result.expand_icon = true
	return result
