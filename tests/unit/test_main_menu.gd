extends UiTestBase
## T-052: ana menü (UI §4.1): sola hizalı liste, istatistik şeridi, üç girdiyle gezinti.


func test_shows_the_menu_in_order_with_play_focused() -> void:
	var app := _app()
	await wait_process_frames(2)
	var menu := app.screen as MainMenu
	assert_not_null(menu)
	var labels: Array[String] = []
	for button: Button in menu.find_children("*", "Button", true, false):
		if button.theme_type_variation == UiTheme.MENU:
			labels.append(button.text)
	assert_eq(labels, [tr("menu.play"), tr("menu.practice"), tr("menu.settings"), tr("menu.quit")])
	assert_eq((_focused() as Button).text, tr("menu.play"))


func test_practice_is_disabled_and_skipped_by_navigation() -> void:
	var app := _app()
	await wait_process_frames(2)
	assert_true(_button(app, tr("menu.practice")).disabled)
	await _press("ui_down")
	assert_eq((_focused() as Button).text, tr("menu.settings"))
	await _press("ui_down")
	assert_eq((_focused() as Button).text, tr("menu.quit"))
	await _press("ui_up")
	assert_eq((_focused() as Button).text, tr("menu.settings"))


func test_gamepad_a_and_b_are_menu_actions() -> void:
	_app()
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	assert_true(InputMap.action_has_event("ui_accept", a))
	assert_true(InputMap.action_has_event("ui_cancel", b))


func test_statistics_strip_shows_the_three_counters() -> void:
	var app: App = load("res://src/ui/app.tscn").instantiate()
	app.settings_path = ""
	app.stats_path = ""
	app.stats = Stats.new()
	app.stats.matches = 42
	app.stats.wins = 27
	app.stats.losses = 15
	add_child_autofree(app)
	await wait_process_frames(1)
	assert_eq((app.screen as MainMenu).stat_values(), ["42", "27", "15"])


func test_quit_asks_the_app_to_close() -> void:
	var app := _app()
	await wait_process_frames(1)
	app.quit_enabled = false
	watch_signals(app)
	_button(app, tr("menu.quit")).pressed.emit()
	assert_signal_emitted(app, "quit_requested")


func test_play_leaves_the_menu() -> void:
	var app := _app()
	await wait_process_frames(1)
	_button(app, tr("menu.play")).pressed.emit()
	await wait_process_frames(2)
	assert_false(app.screen is MainMenu)


func test_command_line_options_start_the_game_directly() -> void:
	assert_true(App.wants_direct_game(PackedStringArray(["--players=3"])))
	assert_true(App.wants_direct_game(PackedStringArray(["--modes=mouse"])))
	assert_false(App.wants_direct_game(PackedStringArray()))
