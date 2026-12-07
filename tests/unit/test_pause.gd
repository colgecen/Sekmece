extends UiTestBase
## T-057: Esc duraklatması (UI §4.4): oyun gerçekten durur; Devam, Ayarlar, Ana Menü.


func _playing() -> Array:
	var app := _app()
	app.start_match(MatchConfig.defaults(app.config), 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.set_process(false)
	return [app, game]


func _escape(game: GameRoot) -> void:
	game._unhandled_input(_key(KEY_ESCAPE, true))
	await wait_process_frames(1)


func test_escape_freezes_the_simulation_and_the_animations() -> void:
	var pair: Array = await _playing()
	var game: GameRoot = pair[1]
	game._unhandled_input(_key(KEY_Q, true))
	game.advance(1.0 / 60.0)
	var tick := game.sim.tick
	var smoke := game.board.effects.active
	await _escape(game)
	assert_true(game.user_paused)
	game.advance(2.0)
	assert_eq(game.sim.tick, tick)
	assert_eq(game.board.effects.active, smoke, "efektler de donar")


func test_pause_panel_offers_three_choices_with_resume_focused() -> void:
	var pair: Array = await _playing()
	var app: App = pair[0]
	await _escape(pair[1])
	var panel := app.overlay as PauseMenu
	assert_not_null(panel)
	for key: String in ["pause.resume", "menu.settings", "pause.menu"]:
		assert_not_null(_button(panel, tr(key)), key)
	assert_eq((_focused() as Button).text, tr("pause.resume"))


func test_resume_continues_from_the_same_tick() -> void:
	var pair: Array = await _playing()
	var app: App = pair[0]
	var game: GameRoot = pair[1]
	game.advance(0.1)
	var tick := game.sim.tick
	await _escape(game)
	_button(app.overlay, tr("pause.resume")).pressed.emit()
	await wait_process_frames(2)
	assert_null(app.overlay)
	game.advance(1.0 / 60.0)
	assert_eq(game.sim.tick, tick + 2)


func test_escape_on_the_panel_also_resumes() -> void:
	var pair: Array = await _playing()
	var app: App = pair[0]
	await _escape(pair[1])
	await _press("ui_cancel")
	await wait_process_frames(2)
	assert_null(app.overlay)
	assert_false((pair[1] as GameRoot).user_paused)


func test_settings_from_pause_return_to_pause_and_apply_on_resume() -> void:
	var pair: Array = await _playing()
	var app: App = pair[0]
	var game: GameRoot = pair[1]
	await _escape(game)
	_button(app.overlay, tr("menu.settings")).pressed.emit()
	await wait_process_frames(2)
	var settings := app.overlay as SettingsScreen
	assert_not_null(settings)
	settings.start_capture("fire", 0)
	settings.capture_event(_key(KEY_SPACE, true))
	settings.back()
	await wait_process_frames(2)
	assert_true(app.overlay is PauseMenu, "ayarlardan duraklatmaya döner")
	assert_true(app.screen == game, "maç kaybolmaz")
	_button(app.overlay, tr("pause.resume")).pressed.emit()
	await wait_process_frames(2)
	game._unhandled_input(_key(KEY_SPACE, true))
	game.advance(1.0 / 60.0)
	assert_gt(game.sim.bullets.count, 0, "yeni atama maçta geçerli")


func test_main_menu_abandons_the_match_without_counting_it() -> void:
	var pair: Array = await _playing()
	var app: App = pair[0]
	await _escape(pair[1])
	_button(app.overlay, tr("pause.menu")).pressed.emit()
	await wait_process_frames(2)
	assert_true(app.screen is MainMenu)
	assert_null(app.overlay)
	assert_eq(app.stats.matches, 0, "terk edilen maç sayılmaz")


func test_gamepad_start_pauses_too() -> void:
	var pair: Array = await _playing()
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	(pair[1] as GameRoot)._unhandled_input(start)
	assert_true((pair[1] as GameRoot).user_paused)


func test_strip_is_translated_in_both_languages() -> void:
	var pair: Array = await _playing()
	var game: GameRoot = pair[1]
	I18n.apply("en")
	game.apply_settings()
	assert_eq(game.hud.round_text(), tr("hud.round") % 1)
	pair[0].settings.language = "en"
	game.apply_settings()
	assert_eq(game.hud.round_text(), "Round 1")
	pair[0].settings.language = "tr"
	game.apply_settings()
	assert_eq(game.hud.round_text(), "Tur 1")


func test_pausing_while_aiming_the_laser_does_not_fire_it() -> void:
	var pair: Array = await _playing()
	var game: GameRoot = pair[1]
	game.sim.give_weapon(0, Weapon.Kind.LASER)
	game._unhandled_input(_key(KEY_Q, true))
	game.advance(1.0 / 60.0)
	assert_true(game.sim.tanks[0].charging)
	await _escape(game)
	game.resume()
	game.advance(1.0 / 60.0)
	assert_eq(game.sim.tanks[0].weapon, Weapon.Kind.LASER, "tuş bırakılmadan ateşlenmez")
	assert_true(game.sim.tanks[0].alive)
