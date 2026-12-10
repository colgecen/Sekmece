class_name UiTheme
extends RefCounted
## Temayı belirteçlerden kurar (UI §2-§3). Düz stil: gölge, gradyan, parıltı yok.

const REGULAR: Font = preload("res://assets/fonts/BarlowSemiCondensed-Regular.ttf")
const SEMIBOLD: Font = preload("res://assets/fonts/BarlowSemiCondensed-SemiBold.ttf")
## Düğme türevleri (theme_type_variation).
const PRIMARY := &"PrimaryButton"
const MENU := &"MenuButtonRow"
const SEGMENT := &"SegmentButton"
## Sekme: zeminsiz yazı, seçili olanın altı çizili.
const TAB := &"TabButton"
## Atanmamış tuş yuvası: çerçevesiz, soluk.
const EMPTY_SLOT := &"EmptySlotButton"
const GRABBER: int = 16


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
	# Açık zeminde açmak görünmez: üzerine gelince koyulaşır.
	var hover := fill.darkened(0.06) if Tokens.light else fill.lightened(0.06)
	theme.set_stylebox("hover", type, box(hover, border, Tokens.BORDER_W))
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
	_tabs(theme)
	_empty_slot(theme)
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


static func _tabs(theme: Theme) -> void:
	theme.set_type_variation(TAB, "Button")
	var idle := box(Color.TRANSPARENT, Color.TRANSPARENT)
	var chosen := box(Color.TRANSPARENT, Tokens.ACCENT)
	chosen.set_corner_radius_all(0)
	chosen.border_width_bottom = Tokens.MARK_W
	for state in ["normal", "disabled"]:
		theme.set_stylebox(state, TAB, idle)
	theme.set_stylebox("hover", TAB, box(Tokens.SURFACE, Color.TRANSPARENT))
	theme.set_stylebox("pressed", TAB, chosen)
	theme.set_stylebox("hover_pressed", TAB, chosen)
	theme.set_stylebox("focus", TAB, _focus_ring())
	for state in ["font_color", "font_focus_color"]:
		theme.set_color(state, TAB, Tokens.TEXT_MUTED)
	for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, TAB, Tokens.TEXT)


static func _empty_slot(theme: Theme) -> void:
	theme.set_type_variation(EMPTY_SLOT, "Button")
	var plain := box(Color.TRANSPARENT, Color.TRANSPARENT)
	for state in ["normal", "disabled"]:
		theme.set_stylebox(state, EMPTY_SLOT, plain)
	for state in ["hover", "pressed"]:
		theme.set_stylebox(state, EMPTY_SLOT, box(Tokens.SURFACE, Color.TRANSPARENT))
	theme.set_stylebox("focus", EMPTY_SLOT, _focus_ring())
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		theme.set_color(state, EMPTY_SLOT, Tokens.TEXT_MUTED)


static func _inputs(theme: Theme) -> void:
	theme.set_stylebox("normal", "LineEdit", box(Tokens.SURFACE_2, Tokens.BORDER, Tokens.BORDER_W))
	theme.set_stylebox("focus", "LineEdit", _focus_ring())
	theme.set_color("font_color", "LineEdit", Tokens.TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", Tokens.TEXT_MUTED)
	theme.set_color("caret_color", "LineEdit", Tokens.TEXT)
	var track := box(Tokens.SURFACE_2, Tokens.BORDER, Tokens.BORDER_W)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	theme.set_stylebox("slider", "HSlider", track)
	var filled := box(Tokens.ACCENT, Tokens.ACCENT)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	# Motorun varsayılan tutamağı açık gridir: açık zeminde kaybolur.
	if Tokens.light:
		for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
			theme.set_icon(icon, "HSlider", _dot(Tokens.ACCENT))


static func _dot(color: Color) -> ImageTexture:
	var image := Image.create_empty(GRABBER, GRABBER, false, Image.FORMAT_RGBA8)
	var centre := Vector2.ONE * GRABBER / 2.0
	for y in GRABBER:
		for x in GRABBER:
			# Kenarda bir piksellik yumuşatma.
			var inside := GRABBER / 2.0 - centre.distance_to(Vector2(x + 0.5, y + 0.5))
			image.set_pixel(x, y, Color(color, clampf(inside, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)
