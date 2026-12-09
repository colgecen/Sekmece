extends UiTestBase
## T-100: tank numaraları ve renkten bağımsız desen işaretleri (TANKS §1, §2).


func _view(index: int, color_index: int = 7) -> TankView:
	var view := TankView.new()
	view.tank_index = index
	view.setup(TankPalette.COLORS[color_index], Config.load_default())
	add_child_autofree(view)
	return view


func test_marks_are_hidden_until_switched_on() -> void:
	var view := _view(2)
	assert_false(view.badge.visible)
	assert_false(view.pattern.visible)
	view.set_marks(true, false)
	assert_true(view.badge.visible)
	assert_false(view.pattern.visible)
	assert_eq(view.badge.text, "3", "tank numarası 1'den başlar")
	view.set_marks(false, true)
	assert_false(view.badge.visible)
	assert_true(view.pattern.visible)


func test_the_badge_stays_upright_while_the_tank_turns() -> void:
	var view := _view(0)
	view.set_marks(true, false)
	var tank := TankState.new()
	tank.place(1.0, 1.0, 2.0)
	view.refresh(tank, 1.0, 0.0)
	assert_almost_eq(view.hull.rotation, 2.0, 1e-9)
	assert_eq(view.badge.get_parent(), view, "dönen gövdeye ya da kuleye bağlı değil")
	assert_almost_eq(view.badge.global_rotation, 0.0, 1e-9)


func test_every_one_of_eight_patterns_is_different_and_fits_the_dome() -> void:
	var seen := {}
	for index in 8:
		var shape := TankPattern.shape(index)
		seen[var_to_str(shape)] = true
		for point: Vector2 in shape.points:
			assert_lte((point - TankPattern.CENTRE).length(), TankPattern.REACH, "desen %d" % index)
	assert_eq(seen.size(), 8)
	# Sekizden fazla tank (olmaz) ama çökmesin: başa sarar.
	assert_eq(var_to_str(TankPattern.shape(8)), var_to_str(TankPattern.shape(0)))


func test_ink_contrasts_with_every_palette_colour() -> void:
	for color in TankPalette.COLORS:
		var fill: Color = color.lightened(0.12)
		var ink := TankMarks.ink_on(fill)
		var light := maxf(Tokens.relative_luminance(ink), Tokens.relative_luminance(fill)) + 0.05
		var dark := minf(Tokens.relative_luminance(ink), Tokens.relative_luminance(fill)) + 0.05
		assert_gte(light / dark, 3.0, "%s" % color)


func test_the_board_applies_the_settings_to_every_tank() -> void:
	var app := _app()
	app.settings.tank_numbers = true
	app.settings.tank_patterns = true
	app.start_match(_two_humans(app), 3)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	assert_eq(game.board.tank_views.size(), 2)
	for i in 2:
		var view := game.board.tank_views[i]
		assert_true(view.badge.visible)
		assert_true(view.pattern.visible)
		assert_eq(view.badge.text, str(i + 1))
	app.settings.tank_numbers = false
	game.apply_settings()
	assert_false(game.board.tank_views[0].badge.visible)
	assert_true(game.board.tank_views[0].pattern.visible)


func test_the_accessibility_tab_offers_both_and_saves_them() -> void:
	var app := _app()
	app.show_screen(&"settings")
	await wait_process_frames(2)
	var screen := app.screen as SettingsScreen
	screen.show_tab(3)
	await wait_process_frames(1)
	assert_true(screen.toggles.has("access.numbers"))
	assert_true(screen.toggles.has("access.patterns"))
	screen.toggles["access.patterns"].set_on(true)
	assert_true(app.settings.tank_patterns)
	var loaded := Settings.from_dict(app.settings.to_dict())
	assert_true(loaded.tank_patterns)
	assert_false(loaded.recovered)


func test_a_new_setting_in_an_old_file_is_not_an_error() -> void:
	var data := Settings.new().to_dict()
	(data["accessibility"] as Dictionary).erase("tank_patterns")
	var loaded := Settings.from_dict(data)
	assert_false(loaded.tank_patterns)
	assert_false(loaded.recovered)
