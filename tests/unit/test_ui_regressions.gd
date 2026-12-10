extends UiTestBase
## Faz 4-5 incelemesinde bulunan hataların testleri. Düğmeler `pressed.emit()` ile değil,
## gerçek fare / tuş / kol olaylarıyla sınanır: önceki testler bu yüzden bu hataları kaçırdı.

var _view: SubViewport


func _real_app() -> App:
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	add_child_autofree(_view)
	var app: App = load("res://src/ui/app.tscn").instantiate()
	app.settings_path = ""
	app.stats_path = ""
	app.settings = Settings.new()
	app.settings.players[0].mode = PlayerControls.Mode.CLASSIC
	_view.add_child(app)
	return app


func _send(event: InputEvent) -> void:
	_view.push_input(event, true)


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	_send(move)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = down
		_send(event)
	await wait_process_frames(2)


func _tap(code: Key) -> void:
	for down: bool in [true, false]:
		var event := _key(code, down)
		event.keycode = code
		_send(event)
	await wait_process_frames(2)


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		_send(event)
	await wait_process_frames(2)


func _settings_page(app: App) -> SettingsScreen:
	app.show_screen(&"settings")
	await wait_process_frames(3)
	return app.screen as SettingsScreen


func _bound(app: App, player: int, action: String) -> String:
	var controls := app.settings.players[player]
	return Binding.to_text(controls.get_binding(controls.mode, action, 0))


## P1 ateşine P2'nin "ileri" tuşunu vererek çakışma penceresini açar.
func _open_conflict(app: App) -> SettingsScreen:
	var page: SettingsScreen = await _settings_page(app)
	await _click(page.binding_button("fire", 0))
	await _tap(KEY_UP)
	assert_true(page.conflict_panel.visible, "çakışma penceresi")
	return page


func test_clicking_swap_swaps_instead_of_binding_the_mouse() -> void:
	var app := _real_app()
	var page: SettingsScreen = await _open_conflict(app)
	await _click(_button(page.conflict_panel, tr("bind.swap")))
	assert_eq(_bound(app, 0, "fire"), "key:Up")
	assert_eq(_bound(app, 1, "forward"), "key:Q")
	assert_false(page.conflict_panel.visible)


func test_clicking_cancel_changes_nothing() -> void:
	var app := _real_app()
	var page: SettingsScreen = await _open_conflict(app)
	await _click(_button(page.conflict_panel, tr("bind.cancel")))
	assert_eq(_bound(app, 0, "fire"), "key:Q")
	assert_false(page.conflict_panel.visible)


func test_enter_and_pad_a_answer_the_dialog() -> void:
	var app := _real_app()
	var page: SettingsScreen = await _open_conflict(app)
	await _tap(KEY_ENTER)
	assert_eq(_bound(app, 0, "fire"), "key:Up", "odak Değiş Tokuş'ta")
	assert_false(page.conflict_panel.visible)
	await _click(page.binding_button("fire", 0))
	await _tap(KEY_DOWN)
	_ensure_pad_actions()
	await _pad(JOY_BUTTON_A)
	assert_eq(_bound(app, 0, "fire"), "key:Down")


func _ensure_pad_actions() -> void:
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	assert_true(InputMap.action_has_event("ui_accept", a))


func test_escape_closes_the_dialog_without_script_errors() -> void:
	var app := _real_app()
	var page: SettingsScreen = await _open_conflict(app)
	await _tap(KEY_ESCAPE)
	assert_false(page.conflict_panel.visible)
	assert_eq(_bound(app, 0, "fire"), "key:Q")
	assert_true(app.screen == page, "ilk Esc yalnız pencereyi kapatır")


func test_focus_survives_closing_the_dialog_and_rebuilding_the_tab() -> void:
	var app := _real_app()
	var page: SettingsScreen = await _open_conflict(app)
	await _click(_button(page.conflict_panel, tr("bind.cancel")))
	assert_not_null(_view.gui_get_focus_owner(), "iptalden sonra")
	await _click(page.mode_choice.button(1))
	assert_not_null(_view.gui_get_focus_owner(), "mod değişince")
	assert_eq(_view.gui_get_focus_owner(), page.mode_choice.button(1))


func test_removing_a_player_keeps_focus() -> void:
	var app := _real_app()
	app.settings.last_match = _two_humans(app).to_dict()
	app.show_screen(&"setup")
	await wait_process_frames(3)
	var setup := app.screen as MatchSetup
	await _click(_button(setup, tr("setup.remove")))
	assert_eq(setup.player_rows(), 1)
	assert_not_null(_view.gui_get_focus_owner())


func _paused(app: App) -> GameRoot:
	app.start_match(_two_humans(app), 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	await _tap(KEY_ESCAPE)
	assert_true(game.user_paused)
	return game


func test_escape_and_start_leave_the_pause_menu() -> void:
	var app := _real_app()
	var game: GameRoot = await _paused(app)
	await _tap(KEY_ESCAPE)
	assert_false(game.user_paused, "ikinci Esc devam ettirir")
	assert_null(app.overlay)
	await _pad(JOY_BUTTON_START)
	assert_true(game.user_paused)
	await _pad(JOY_BUTTON_START)
	assert_false(game.user_paused, "Start da devam ettirir")


func test_mouse_works_in_settings_opened_from_pause_and_escape_goes_back() -> void:
	var app := _real_app()
	var game: GameRoot = await _paused(app)
	await _click(_button(app.overlay, tr("menu.settings")))
	var page := app.overlay as SettingsScreen
	assert_not_null(page)
	await _click(page.tabs.button(2))
	assert_eq(page.tab, 2, "sekmeye tıklanabilmeli")
	await _tap(KEY_ESCAPE)
	assert_true(app.overlay is PauseMenu, "Esc duraklatmaya döner")
	assert_true(game.user_paused)


func test_hostile_custom_size_does_not_break_setup() -> void:
	for value: Variant in [[12, null], [null, 7], ["a", "b"], [1], {}, [[1], 2]]:
		var setup := MatchConfig.from_dict(Config.load_default(), {"custom_size": value})
		assert_not_null(setup, "%s" % [value])
		assert_eq(setup.custom_size, Vector2i(12, 7), "%s" % [value])


func test_switching_slow_motion_mid_match_keeps_the_ending_one_second() -> void:
	var app := _real_app()
	app.start_match(_two_humans(app), 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.set_process(false)
	for slow: bool in [false, true]:
		app.settings.slow_motion = slow
		game.apply_settings()
		var first := game.sim
		first.tanks[1].alive = false
		var frames := 0
		while game.sim == first and frames < 400:
			game.advance(1.0 / 60.0)
			frames += 1
		assert_between(frames, 58, 63, "ağır çekim=%s" % slow)


func test_scale_chosen_with_the_keyboard_is_applied() -> void:
	var app := _real_app()
	var page: SettingsScreen = await _settings_page(app)
	page.show_tab(2)
	await wait_process_frames(2)
	page.sliders["video.scale"].grab_focus()
	await _tap(KEY_RIGHT)
	assert_almost_eq(app.settings.ui_scale, 1.05, 1e-9)
	assert_almost_eq(app.applied_scale, 1.05, 1e-9, "yalnız kaydedilmez, uygulanır")


func test_resume_keeps_pad_assignments() -> void:
	var app := _real_app()
	app.start_match(_two_humans(app), 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.router.assign_pads(PackedInt32Array())
	game.on_pad_changed(0, true)
	game.on_pad_changed(1, true)
	assert_eq([game.router.pad_of(0), game.router.pad_of(1)], [1, 0])
	game.apply_settings()
	assert_eq([game.router.pad_of(0), game.router.pad_of(1)], [1, 0], "kollar yer değiştirmez")
	app.settings.players[0].gamepad = PlayerControls.PAD_NONE
	game.apply_settings()
	assert_eq(game.router.pad_of(0), -1, "ayar değişirse uygulanır")


func test_stays_paused_until_every_lost_pad_is_back() -> void:
	var app := _real_app()
	app.start_match(_two_humans(app), 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.router.assign_pads(PackedInt32Array())
	game.on_pad_changed(0, true)
	game.on_pad_changed(1, true)
	game.on_pad_changed(0, false)
	game.on_pad_changed(1, false)
	game.on_pad_changed(0, true)
	assert_true(game.pad_paused, "biri hâlâ eksik")
	game.on_pad_changed(1, true)
	assert_false(game.pad_paused)


func test_pad_start_cannot_be_bound_and_cancels_capture() -> void:
	var app := _real_app()
	var page: SettingsScreen = await _settings_page(app)
	await _click(page.binding_button("fire", 0))
	await _pad(JOY_BUTTON_START)
	assert_false(page.is_capturing(), "kolda Start beklemeyi iptal eder")
	assert_eq(_bound(app, 0, "fire"), "key:Q")
	assert_true(BindingEditor.is_reserved(Binding.pad_button(0, JOY_BUTTON_START)))


func test_only_one_player_can_be_in_mouse_mode() -> void:
	var app := _real_app()
	app.settings.last_match = _two_humans(app).to_dict()
	app.show_screen(&"setup")
	await wait_process_frames(3)
	var setup := app.screen as MatchSetup
	await _click(setup.mode_choices[0].button(PlayerControls.Mode.MOUSE))
	await _click(setup.mode_choices[1].button(PlayerControls.Mode.MOUSE))
	assert_eq(setup.mode_choices[1].selected, PlayerControls.Mode.MOUSE, "son seçen alır")
	assert_ne(setup.mode_choices[0].selected, PlayerControls.Mode.MOUSE)
	var page: SettingsScreen = await _settings_page(app)
	app.settings.players[0].mode = PlayerControls.Mode.MOUSE
	page.player = 1
	page.show_tab(0)
	await wait_process_frames(2)
	await _click(page.mode_choice.button(PlayerControls.Mode.MOUSE))
	assert_eq(app.settings.players[1].mode, PlayerControls.Mode.MOUSE)
	assert_ne(app.settings.players[0].mode, PlayerControls.Mode.MOUSE)


func test_conflicts_that_appear_after_a_mode_change_are_shown() -> void:
	var app := _real_app()
	app.settings.players[1].set_binding(
		PlayerControls.Mode.DIRECTION, "fire", 0, Binding.key(KEY_W)
	)
	var page: SettingsScreen = await _settings_page(app)
	page.player = 1
	page.show_tab(0)
	await wait_process_frames(2)
	await _click(page.mode_choice.button(PlayerControls.Mode.DIRECTION))
	assert_ne(page.message_text(), "", "çakışma uyarısı görünür")
