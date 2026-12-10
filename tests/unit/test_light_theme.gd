extends UiTestBase
## T-107: açık tema ve ayarlar ekranının yeni düzeni (UI §2, §4.3).

const PATH := "user://test_tmp/light_theme.json"


func before_each() -> void:
	_cleanup()


func after_each() -> void:
	Tokens.apply(false)
	RenderingServer.set_default_clear_color(Tokens.BG)


func after_all() -> void:
	_cleanup()
	DirAccess.remove_absolute("user://test_tmp")


func _cleanup() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _app() -> App:
	var app: App = load("res://src/ui/app.tscn").instantiate()
	app.settings_path = PATH
	app.stats_path = ""
	add_child_autofree(app)
	return app


func _page(app: App) -> SettingsScreen:
	app.show_screen(&"settings")
	await wait_process_frames(2)
	return app.screen as SettingsScreen


func _contrast(a: Color, b: Color) -> float:
	var first := Tokens.relative_luminance(a) + 0.05
	var second := Tokens.relative_luminance(b) + 0.05
	return maxf(first, second) / minf(first, second)


func test_both_themes_keep_text_readable() -> void:
	for light: bool in [false, true]:
		Tokens.apply(light)
		for background: Color in [Tokens.BG, Tokens.SURFACE, Tokens.SURFACE_2]:
			assert_gte(_contrast(Tokens.TEXT, background), 4.5, "metin, açık=%s" % light)
		assert_gte(_contrast(Tokens.TEXT_MUTED, Tokens.BG), 4.5, "ikincil, açık=%s" % light)
		# Ana düğme: zemin rengi vurgu dolgusunun üstünde yazı olur.
		assert_gte(_contrast(Tokens.BG, Tokens.ACCENT), 4.5, "vurgu, açık=%s" % light)
		for verdict: Color in [Tokens.WIN, Tokens.LOSE]:
			assert_gte(_contrast(verdict, Tokens.BG), 4.5, "sonuç, açık=%s" % light)


func test_light_theme_inks_bullets_black() -> void:
	Tokens.apply(true)
	assert_eq(Tokens.ink_for(Tokens.BG), Color.BLACK)
	assert_eq(Tokens.WALL, Tokens.TEXT_MUTED)
	Tokens.apply(false)
	assert_eq(Tokens.ink_for(Tokens.BG), Color.WHITE)


func test_the_overlay_veil_follows_the_theme() -> void:
	assert_eq(Tokens.dim_color(), Color(0.0, 0.0, 0.0, Tokens.DIM))
	Tokens.apply(true)
	assert_eq(Color(Tokens.dim_color(), 1.0), Tokens.BG)
	assert_gt(Tokens.dim_color().a, Tokens.DIM)


func test_theme_choice_is_saved_and_applied_at_once() -> void:
	var app := _app()
	var page: SettingsScreen = await _page(app)
	page.show_tab(2)
	page.theme_choice.choose(1)
	await wait_process_frames(2)
	assert_true(Settings.load_from(PATH).light_theme)
	assert_true(Tokens.light)
	var box := page.theme_of_app().get_stylebox("normal", "Button") as StyleBoxFlat
	assert_eq(box.bg_color, Tokens.SURFACE_2, "tema yeniden kuruldu")
	assert_eq(page.tab, 2, "aynı sekmede kalınır")


func test_saved_light_theme_is_applied_on_start() -> void:
	var settings := Settings.new()
	settings.light_theme = true
	settings.save_to(PATH)
	_app()
	assert_true(Tokens.light)


func test_empty_binding_slots_are_quiet() -> void:
	var page: SettingsScreen = await _page(_app())
	assert_eq(page.binding_button("fire", 0).theme_type_variation, &"")
	assert_eq(page.binding_button("fire", 1).theme_type_variation, UiTheme.EMPTY_SLOT)
	var empty := UiTheme.build().get_stylebox("normal", UiTheme.EMPTY_SLOT) as StyleBoxFlat
	assert_eq(empty.border_width_top, 0, "boş yuvada çerçeve yok")


func test_player_choice_shows_tank_colours() -> void:
	var app := _app()
	var page: SettingsScreen = await _page(app)
	for i in Settings.PLAYERS:
		assert_not_null(page.player_choice.button(i).icon, "oyuncu %d" % (i + 1))
	var first := page.player_choice.button(0).icon.get_image().get_pixel(0, 0)
	var wanted := TankPalette.default_for(0)
	assert_almost_eq(first.b, wanted.b, 0.01)
	assert_almost_eq(first.r, wanted.r, 0.01)


func test_the_content_is_a_centred_column() -> void:
	var page: SettingsScreen = await _page(_app())
	var column := page.tabs.get_parent() as Control
	var left := column.global_position.x
	var right := page.size.x - left - column.size.x
	assert_almost_eq(left, right, 1.0)
	assert_lte(column.size.x, SettingsScreen.PAGE_WIDTH + 1.0)


func test_running_match_repaints_after_a_theme_change() -> void:
	var app := _app()
	var setup := MatchConfig.defaults(app.config)
	app.start_match(setup, 7)
	var game := app.screen as GameRoot
	app.settings.light_theme = true
	app.apply_theme()
	game.apply_settings()
	assert_eq(game.hud.strip_color(), Tokens.SURFACE)
