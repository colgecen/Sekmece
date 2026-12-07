class_name UiTheme
extends RefCounted
## Temayı belirteçlerden kurar (UI §2-§3). Düz stil: gölge, gradyan, parıltı yok.

const REGULAR: Font = preload("res://assets/fonts/BarlowSemiCondensed-Regular.ttf")
const SEMIBOLD: Font = preload("res://assets/fonts/BarlowSemiCondensed-SemiBold.ttf")
## Düğme türevleri (theme_type_variation).
const PRIMARY := &"PrimaryButton"
const MENU := &"MenuButtonRow"
const SEGMENT := &"SegmentButton"


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = REGULAR
	theme.default_font_size = Tokens.FONT_BODY
	theme.set_color("font_color", "Label", Tokens.TEXT)
	_buttons(theme)
	_inputs(theme)
	return theme


static func box(fill: Color, border: Color, width: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(Tokens.RADIUS)
	style.content_margin_left = Tokens.SPACE_M
	style.content_margin_right = Tokens.SPACE_M
	style.content_margin_top = Tokens.SPACE_S
	style.content_margin_bottom = Tokens.SPACE_S
	return style


static func _focus_ring() -> StyleBoxFlat:
	var ring := box(Color.TRANSPARENT, Tokens.ACCENT, Tokens.FOCUS_W)
	ring.draw_center = false
	return ring


static func _button_type(
	theme: Theme, type: StringName, fill: Color, border: Color, text: Color
) -> void:
	theme.set_stylebox("normal", type, box(fill, border, Tokens.BORDER_W))
	theme.set_stylebox("hover", type, box(fill.lightened(0.06), border, Tokens.BORDER_W))
	theme.set_stylebox("pressed", type, box(fill.darkened(0.08), border, Tokens.BORDER_W))
	theme.set_stylebox("disabled", type, box(Tokens.SURFACE, Tokens.BORDER, Tokens.BORDER_W))
	theme.set_stylebox("focus", type, _focus_ring())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, type, text)
	theme.set_color("font_hover_pressed_color", type, text)
	theme.set_color("font_disabled_color", type, Tokens.TEXT_MUTED)


static func _buttons(theme: Theme) -> void:
	_button_type(theme, &"Button", Tokens.SURFACE_2, Tokens.BORDER, Tokens.TEXT)
	theme.set_type_variation(PRIMARY, "Button")
	_button_type(theme, PRIMARY, Tokens.ACCENT, Tokens.ACCENT, Tokens.BG)
	# Segment: seçili (basılı) olan vurgu dolgulu.
	theme.set_type_variation(SEGMENT, "Button")
	_button_type(theme, SEGMENT, Tokens.SURFACE_2, Tokens.BORDER, Tokens.TEXT)
	theme.set_stylebox("pressed", SEGMENT, box(Tokens.ACCENT, Tokens.ACCENT, Tokens.BORDER_W))
	theme.set_color("font_pressed_color", SEGMENT, Tokens.BG)
	theme.set_color("font_hover_pressed_color", SEGMENT, Tokens.BG)
	# Menü satırı: zeminsiz, odakta solda 3 px vurgu çubuğu.
	theme.set_type_variation(MENU, "Button")
	var plain := box(Color.TRANSPARENT, Color.TRANSPARENT)
	var marked := box(Tokens.SURFACE, Tokens.ACCENT)
	marked.border_width_left = Tokens.MARK_W
	for state in ["normal", "disabled"]:
		theme.set_stylebox(state, MENU, plain)
	for state in ["hover", "pressed", "focus"]:
		theme.set_stylebox(state, MENU, marked)
	theme.set_color("font_disabled_color", MENU, Tokens.TEXT_MUTED)
	theme.set_font_size("font_size", MENU, Tokens.FONT_HEADING)


static func _inputs(theme: Theme) -> void:
	theme.set_stylebox("normal", "LineEdit", box(Tokens.SURFACE_2, Tokens.BORDER, Tokens.BORDER_W))
	theme.set_stylebox("focus", "LineEdit", _focus_ring())
	theme.set_color("font_color", "LineEdit", Tokens.TEXT)
	var track := box(Tokens.SURFACE_2, Tokens.BORDER, Tokens.BORDER_W)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	theme.set_stylebox("slider", "HSlider", track)
	var filled := box(Tokens.ACCENT, Tokens.ACCENT)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
