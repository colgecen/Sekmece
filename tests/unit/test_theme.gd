extends GutTest
## T-050: karanlık tema belirteçleri (UI §2) ve yazı tipi.


func test_tokens_match_the_design_table() -> void:
	assert_eq(Tokens.BG, Color("#121417"))
	assert_eq(Tokens.SURFACE, Color("#1A1D21"))
	assert_eq(Tokens.SURFACE_2, Color("#22262B"))
	assert_eq(Tokens.BORDER, Color("#2E333A"))
	assert_eq(Tokens.TEXT, Color("#E6E8EB"))
	assert_eq(Tokens.TEXT_MUTED, Color("#8B929B"))
	assert_eq(Tokens.ACCENT, Color("#5EA1FF"))
	assert_eq(Tokens.WIN, Color("#4ADE80"))
	assert_eq(Tokens.LOSE, Color("#F87171"))
	assert_eq(Tokens.RADIUS, 4)


func test_fonts_draw_turkish_letters() -> void:
	for font: Font in [UiTheme.REGULAR, UiTheme.SEMIBOLD]:
		for c in "ğĞşŞıİöÖüÜçÇ0123456789":
			assert_true(font.has_char(c.unicode_at(0)), c)


func test_theme_uses_the_single_font_and_a_visible_focus() -> void:
	var theme := UiTheme.build()
	assert_eq(theme.default_font, UiTheme.REGULAR)
	assert_eq(theme.default_font_size, 16)
	var focus := theme.get_stylebox("focus", "Button") as StyleBoxFlat
	assert_eq(focus.border_color, Tokens.ACCENT)
	assert_eq(focus.border_width_left, 2, "odakta 2 px vurgu çerçevesi")
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box := theme.get_stylebox(state, "Button") as StyleBoxFlat
		assert_lte(box.corner_radius_top_left, 4, state)
		assert_eq(box.shadow_size, 0, "gölge yok: %s" % state)


func test_primary_button_variation_is_accent_filled() -> void:
	var theme := UiTheme.build()
	var box := theme.get_stylebox("normal", UiTheme.PRIMARY) as StyleBoxFlat
	assert_eq(box.bg_color, Tokens.ACCENT)
	# Açık metin vurgu zemininde okunmaz (kontrast 2.2); koyu metin kullanılır.
	assert_eq(theme.get_color("font_color", UiTheme.PRIMARY), Tokens.BG)
