extends UiTestBase
## T-067: Gelişmiş Maç sekmesi, "Özel" seçeneği ve oyunun kuralları kullanması.


func _settings_tab() -> Array:
	var app := _app()
	app.show_screen(&"settings")
	await wait_process_frames(2)
	var screen := app.screen as SettingsScreen
	screen.show_tab(5)
	await wait_process_frames(1)
	return [app, screen]


func test_advanced_tab_starts_with_the_default_rules() -> void:
	var screen: SettingsScreen = (await _settings_tab())[1]
	assert_eq(screen.steppers["rules.max_bullets"].value, 5)
	assert_eq(screen.steppers["rules.lifetime"].value, 10)
	assert_eq(int(screen.sliders["rules.tank_speed"].value), 100)
	assert_eq(int(screen.sliders["rules.bullet_speed"].value), 100)
	assert_eq(screen.frequency_choice.selected, 1)


func test_editing_a_rule_selects_the_custom_set() -> void:
	var pair: Array = await _settings_tab()
	var app: App = pair[0]
	var screen: SettingsScreen = pair[1]
	screen.steppers["rules.max_bullets"].grab_focus()
	await _press("ui_right")
	screen.frequency_choice.button(2).grab_focus()
	await _press("ui_accept")
	assert_eq(app.settings.match_rules["max_bullets"], 6)
	assert_eq(app.settings.match_rules["frequency"], "often")
	assert_eq(app.settings.last_match["preset"], "custom")
	app.show_screen(&"setup")
	await wait_process_frames(2)
	var setup := app.screen as MatchSetup
	assert_eq(setup.setup.preset, "custom")
	assert_eq(setup.rules_choice.selected, 4)
	assert_eq(setup.rules_choice.button(4).text, tr("preset.custom"))


func test_reset_restores_the_default_rules() -> void:
	var pair: Array = await _settings_tab()
	var app: App = pair[0]
	var screen: SettingsScreen = pair[1]
	screen.steppers["rules.lifetime"].set_value(20)
	_button(screen, tr("settings.reset")).pressed.emit()
	await wait_process_frames(1)
	assert_eq(app.settings.match_rules, {})
	assert_eq(screen.steppers["rules.lifetime"].value, 10)


func test_the_match_runs_with_the_chosen_rules() -> void:
	var app := _app()
	app.settings.match_rules = {"max_bullets": 2}
	var setup := MatchConfig.defaults(app.config)
	setup.preset = "custom"
	app.start_match(setup, 1)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	assert_eq(game.sim.gun.max_per_tank, 2)
	assert_eq(app.config.get_int("bullet.max_per_tank"), 5, "temel ayar değişmez")


func test_rules_are_fixed_for_the_running_match() -> void:
	var app := _app()
	var setup := MatchConfig.defaults(app.config)
	setup.preset = "chaos"
	app.start_match(setup, 1)
	await wait_process_frames(2)
	app.settings.match_rules = {"max_bullets": 1}
	var game := app.screen as GameRoot
	game.apply_settings()
	assert_eq(game.sim.gun.max_per_tank, 8)
	assert_eq(game.rules.get_float("bullet.lifetime"), 15.0)


func test_settings_file_round_trip_keeps_the_rules() -> void:
	var settings := Settings.new()
	settings.match_rules = {"max_bullets": 7, "frequency": "often"}
	var loaded := Settings.from_dict(settings.to_dict())
	assert_eq(loaded.match_rules, settings.match_rules)
	assert_false(loaded.recovered)
