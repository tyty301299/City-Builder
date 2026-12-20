class_name HUDTheme
extends RefCounted
## "Phố Việt tí hon" HUD look: warm white chips, leaf-green actions, gold money.

const INK := Color("1e2b24")
const MUTED := Color("5f6d64")
const GREEN := Color("2f8a57")
const GREEN_DARK := Color("1f6a41")
const SURFACE := Color("fffcf4")
const SURFACE_DIM := Color("f3eddd")
const LINE := Color("e6dcc4")
const RED := Color("d64933")
const GOLD := Color("e8b04a")
const GOLD_TEXT := Color("9a6512")
const MINT := Color("dff1e6")
const WATER := Color("4fa6a8")
const SHADE := Color(0.12, 0.09, 0.03, 0.22)
const DISPLAY_PATH := "res://fonts/lilita_one_regular.ttf"
const MIN_FONT: int = 21
const TOUCH: float = 84.0

static var _display: Font
static var _heavy: Font


## Lilita One has no Vietnamese tone marks: use it only when every glyph exists.
static func display_font() -> Font:
	if _display == null:
		_display = load(DISPLAY_PATH) as Font
	return _display


## Emboldened default font for Vietnamese headings that Lilita cannot render.
static func heavy_font() -> Font:
	if _heavy == null:
		var variation := FontVariation.new()
		variation.base_font = ThemeDB.fallback_font
		variation.variation_embolden = 0.7
		_heavy = variation
	return _heavy


static func set_display_text(target: Control, text: String) -> void:
	var font: Font = display_font()
	for i: int in range(text.length()):
		var code: int = text.unicode_at(i)
		if code != 32 and not font.has_char(code):
			font = heavy_font()
			break
	target.set("text", text)
	target.add_theme_font_override("font", font)


static func panel(color: Color = SURFACE, radius: int = 20, padding: int = 16, elevated: bool = true) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	style.anti_aliasing_size = 1.0
	if elevated:
		style.shadow_color = SHADE
		style.shadow_size = 10
		style.shadow_offset = Vector2(0, 4)
	return style


## Button face with a darker lip at the bottom, drawn inset so the hit area stays large.
static func face(color: Color, radius: int, lip: Color, inset: float = 0.0, lip_size: int = 4) -> StyleBoxFlat:
	var style: StyleBoxFlat = panel(color, radius, 10, false)
	style.border_color = lip
	style.border_width_bottom = lip_size
	style.set_expand_margin_all(-inset)
	style.content_margin_left = 12 + inset
	style.content_margin_right = 12 + inset
	style.content_margin_top = 6 + inset
	style.content_margin_bottom = 6 + inset
	if lip_size > 0:
		style.shadow_color = Color(0.12, 0.09, 0.03, 0.16)
		style.shadow_size = 6
		style.shadow_offset = Vector2(0, 3)
	return style


static func make() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 24
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", panel())
	theme.set_constant("separation", "HBoxContainer", 10)
	theme.set_constant("separation", "VBoxContainer", 8)
	var looks: Dictionary = {
		"Button": [SURFACE, Color("fff6e2"), SURFACE_DIM, LINE, INK, GREEN, 18],
		"PrimaryButton": [GREEN, Color("3a9c64"), GREEN_DARK, GREEN_DARK.darkened(0.25), Color.WHITE, Color.WHITE, 18],
		"DangerButton": [RED, Color("e05a44"), RED.darkened(0.12), RED.darkened(0.35), Color.WHITE, Color.WHITE, 18],
		"GoldButton": [GOLD, Color("f0bd5c"), GOLD.darkened(0.1), GOLD.darkened(0.35), INK, INK, 18],
		"RoundButton": [SURFACE, Color("fff6e2"), MINT, LINE, INK, GREEN, 40],
		"DockButton": [Color(1, 1, 1, 0), Color(0.18, 0.54, 0.34, 0.08), MINT, Color(0, 0, 0, 0), INK, GREEN, 20],
		"DockActive": [MINT, MINT, MINT, Color(0, 0, 0, 0), GREEN_DARK, GREEN_DARK, 20],
		"TabButton": [Color(1, 1, 1, 0), Color(0.18, 0.54, 0.34, 0.08), GREEN, Color(0, 0, 0, 0), MUTED, MUTED, 18],
		"CardButton": [Color("fffaf0"), Color("fff3dc"), MINT, LINE, INK, GREEN, 18],
		"FlatButton": [Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(0, 0, 0, 0), INK, GREEN, 18],
		# Chosen option in a small segmented choice (brush size, strength): mint with a green rim.
		"ChoiceActive": [MINT, MINT, MINT, GREEN, GREEN_DARK, GREEN_DARK, 18],
		"RoundActive": [MINT, MINT, MINT, GREEN, GREEN_DARK, GREEN_DARK, 40],
	}
	for type: String in looks:
		var look: Array = looks[type]
		if type != "Button":
			theme.set_type_variation(type, "Button")
		var radius: int = int(look[6])
		var flat: bool = type in ["DockButton", "DockActive", "TabButton", "FlatButton"]
		var inset: float = 8.0 if type in ["RoundButton", "RoundActive"] else (4.0 if type in ["DockButton", "DockActive", "TabButton"] else 0.0)
		var lip: int = 0 if flat else 4
		theme.set_stylebox("normal", type, face(look[0], radius, look[3], inset, lip))
		theme.set_stylebox("hover", type, face(look[1], radius, look[3], inset, lip))
		if type in ["ChoiceActive", "RoundActive"]:
			for state: String in ["normal", "hover"]:
				var chosen: StyleBoxFlat = theme.get_stylebox(state, type)
				chosen.set_border_width_all(3)
				chosen.border_width_bottom = 5
		var pressed: StyleBoxFlat = face(look[2], radius, look[3], inset, 0 if flat else 2)
		pressed.content_margin_top += 0 if flat else 2
		if type == "CardButton":
			pressed.border_color = GREEN
			pressed.set_border_width_all(4)
		if type == "TabButton":
			pressed.bg_color = GREEN
		theme.set_stylebox("pressed", type, pressed)
		theme.set_stylebox("hover_pressed", type, pressed)
		var focus := StyleBoxFlat.new()
		focus.draw_center = false
		focus.border_color = Color(GREEN, 0.75)
		focus.set_border_width_all(3)
		focus.set_corner_radius_all(radius + 2)
		focus.set_expand_margin_all(2.0 - inset)
		theme.set_stylebox("focus", type, focus)
		var disabled: StyleBoxFlat = face(Color("ece6d6") if not flat else Color(1, 1, 1, 0), radius, Color("d8cfb8"), inset, 0 if flat else 3)
		theme.set_stylebox("disabled", type, disabled)
		var pressed_font: Color = Color.WHITE if type == "TabButton" else (GREEN_DARK if look[4] == INK else look[4])
		theme.set_color("font_color", type, look[4])
		theme.set_color("font_hover_color", type, look[4])
		theme.set_color("font_focus_color", type, look[4])
		theme.set_color("font_pressed_color", type, pressed_font)
		theme.set_color("font_hover_pressed_color", type, pressed_font)
		theme.set_color("font_disabled_color", type, Color("9a9686"))
		theme.set_color("icon_normal_color", type, look[5])
		theme.set_color("icon_hover_color", type, look[5])
		theme.set_color("icon_focus_color", type, look[5])
		theme.set_color("icon_pressed_color", type, pressed_font)
		theme.set_color("icon_hover_pressed_color", type, pressed_font)
		theme.set_color("icon_disabled_color", type, Color("a8a392"))
		theme.set_constant("h_separation", type, 8)
		theme.set_font_size("font_size", type, 24)
	theme.set_font("font", "PrimaryButton", heavy_font())
	theme.set_font("font", "DangerButton", heavy_font())
	theme.set_font("font", "GoldButton", heavy_font())
	theme.set_stylebox("background", "ProgressBar", panel(Color("e9e2cf"), 4, 0, false))
	theme.set_stylebox("fill", "ProgressBar", panel(GREEN, 4, 0, false))
	# CheckButton rows used for settings.
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var row: StyleBoxFlat = panel(SURFACE_DIM if state != "focus" else Color(0, 0, 0, 0), 16, 10, false)
		if state == "focus":
			row.draw_center = false
			row.border_color = Color(GREEN, 0.75)
			row.set_border_width_all(3)
		row.content_margin_left = 16
		row.content_margin_right = 16
		theme.set_stylebox(state, "CheckButton", row)
	theme.set_color("font_color", "CheckButton", INK)
	theme.set_color("font_hover_color", "CheckButton", INK)
	theme.set_color("font_pressed_color", "CheckButton", INK)
	theme.set_color("font_hover_pressed_color", "CheckButton", INK)
	theme.set_color("font_focus_color", "CheckButton", INK)
	theme.set_font_size("font_size", "CheckButton", 24)
	for item: String in ["checked", "checked_disabled"]:
		theme.set_icon(item, "CheckButton", load("res://sprites/ui/toggle_on.svg") as Texture2D)
	for item: String in ["unchecked", "unchecked_disabled"]:
		theme.set_icon(item, "CheckButton", load("res://sprites/ui/toggle_off.svg") as Texture2D)
	# Embedded confirmation window.
	var window: StyleBoxFlat = panel(SURFACE, 24, 0)
	window.shadow_size = 24
	window.shadow_color = Color(0, 0, 0, 0.3)
	window.expand_margin_top = 52
	window.set_expand_margin_all(14)
	window.expand_margin_top = 68
	theme.set_stylebox("embedded_border", "Window", window)
	theme.set_stylebox("embedded_unfocused_border", "Window", window)
	theme.set_font("title_font", "Window", heavy_font())
	theme.set_font_size("title_font_size", "Window", 27)
	theme.set_color("title_color", "Window", INK)
	theme.set_constant("title_height", "Window", 56)
	var blank := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	theme.set_icon("close", "Window", blank)
	theme.set_icon("close_pressed", "Window", blank)
	theme.set_stylebox("panel", "AcceptDialog", panel(SURFACE, 0, 8, false))
	theme.set_constant("buttons_separation", "AcceptDialog", 14)
	theme.set_constant("buttons_min_width", "AcceptDialog", 200)
	theme.set_constant("buttons_min_height", "AcceptDialog", 84)
	theme.set_stylebox("panel", "TooltipPanel", panel(INK, 10, 10, false))
	theme.set_color("font_color", "TooltipLabel", SURFACE)
	theme.set_font_size("font_size", "TooltipLabel", 21)
	return theme


static func label(text: String, size: int, color: Color = INK) -> Label:
	var result := Label.new()
	result.text = text
	# iPhone landscape: 1 unit is about 0.54 pt, so 21 px is the ~11 pt floor.
	result.add_theme_font_size_override("font_size", maxi(size, MIN_FONT))
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Heading label in the heavy face.
static func heading(text: String, size: int, color: Color = INK) -> Label:
	var result: Label = label(text, size, color)
	result.add_theme_font_override("font", heavy_font())
	return result


## Number label in the display face (falls back when glyphs are missing).
static func number(text: String, size: int, color: Color = INK) -> Label:
	var result: Label = label("", size, color)
	set_display_text(result, text)
	return result


static func icon_rect(icon_name: String, size: float, tint: Color = Color.WHITE) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load("res://sprites/ui/%s.svg" % icon_name) as Texture2D
	icon.modulate = tint
	icon.custom_minimum_size = Vector2(size, size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return icon


## Coloured disc holding a white icon (stat chips, avatars, mode cards).
static func badge(icon_name: String, size: float, color: Color) -> PanelContainer:
	var disc := PanelContainer.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.custom_minimum_size = Vector2(size, size)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disc.add_theme_stylebox_override("panel", panel(color, int(size / 2.0), 0, false))
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_child(center)
	if not icon_name.is_empty():
		center.add_child(icon_rect(icon_name, size * 0.56))
	return disc


static func button(text: String, icon_name: String = "", variation: String = "Button") -> Button:
	var result := Button.new()
	result.text = text
	result.theme_type_variation = variation
	result.custom_minimum_size = Vector2(84, 84)
	result.focus_mode = Control.FOCUS_ALL
	if not icon_name.is_empty():
		result.icon = load("res://sprites/ui/%s.svg" % icon_name) as Texture2D
		result.add_theme_constant_override("icon_max_width", 28)
		result.expand_icon = true
	return result


## Icon-only round button; the label lives on as tooltip and accessibility name.
static func round_button(icon_name: String, description: String) -> Button:
	var result: Button = button("", icon_name, "RoundButton")
	result.custom_minimum_size = Vector2(84, 84)
	result.tooltip_text = description
	result.accessibility_name = description
	result.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_constant_override("icon_max_width", 32)
	return result
