extends UiTestBase
## T-056: ayarlar ekranı ve tuş atama akışları (CONTROLS §4, UI §4.3).

const PATH := "user://test_tmp/ui_settings.json"
const CLASSIC := PlayerControls.Mode.CLASSIC


func before_each() -> void:
	_cleanup()


func after_all() -> void:
	_cleanup()
	DirAccess.remove_absolute("user://test_tmp")
	TranslationServer.set_locale("tr")


func _cleanup() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _open() -> Array:
	var app: App = load("res://src/ui/app.tscn").instantiate()
	app.settings_path = PATH
	app.stats_path = ""
	add_child_autofree(app)
	app.settings.players[0].mode = CLASSIC
	app.show_screen(&"settings")
	await wait_process_frames(2)
	return [app, app.screen as SettingsScreen]


func _text(app: App, player: int, action: String, slot: int = 0) -> String:
	return Binding.to_text(app.settings.players[player].get_binding(CLASSIC, action, slot))


func _feed(screen: SettingsScreen, code: Key) -> void:
	screen.capture_event(_key(code, true))


func test_has_the_six_tabs() -> void:
	var screen: SettingsScreen = (await _open())[1]
	assert_not_null(screen)
	var texts: Array[String] = []
	for i in 6:
		texts.append(screen.tabs.button(i).text)
	assert_eq(
		texts,
		[
			tr("settings.controls"),
			tr("settings.audio"),
			tr("settings.video"),
			tr("settings.access"),
			tr("settings.language"),
			tr("settings.match")
		]
	)


func test_rebinding_assigns_and_survives_a_restart() -> void:
	var pair: Array = await _open()
	var screen: SettingsScreen = pair[1]
	screen.start_capture("fire", 0)
	assert_eq(screen.binding_button("fire", 0).text, tr("bind.press_key"))
	_feed(screen, KEY_SPACE)
	assert_eq(_text(pair[0], 0, "fire"), "key:Space")
	assert_eq(screen.binding_button("fire", 0).text, "Space")
	var again: Array = await _open()
	assert_eq(_text(again[0], 0, "fire"), "key:Space", "yeniden açınca kalıcı")


func test_escape_cancels_and_delete_clears() -> void:
	var pair: Array = await _open()
	var screen: SettingsScreen = pair[1]
	screen.start_capture("fire", 0)
	_feed(screen, KEY_ESCAPE)
	assert_eq(_text(pair[0], 0, "fire"), "key:Q")
	assert_false(screen.is_capturing())
	screen.start_capture("fire", 0)
	_feed(screen, KEY_DELETE)
	assert_eq(_text(pair[0], 0, "fire"), "")
	assert_eq(screen.binding_button("fire", 0).text, tr("bind.empty"))


func test_conflict_asks_and_swap_exchanges() -> void:
	var pair: Array = await _open()
	var screen: SettingsScreen = pair[1]
	screen.start_capture("fire", 0)
	_feed(screen, KEY_UP)
	assert_eq(_text(pair[0], 0, "fire"), "key:Q", "onaysız üstüne yazılmaz")
	assert_true(screen.conflict_panel.visible)
	var holder := "%s · %s" % [tr("setup.player") % 2, tr("action.forward")]
	assert_eq(screen.conflict_text(), tr("bind.conflict") % holder)
	screen.cancel_conflict()
	assert_false(screen.conflict_panel.visible)
	screen.start_capture("fire", 0)
	_feed(screen, KEY_UP)
	screen.swap_conflict()
	assert_eq(_text(pair[0], 0, "fire"), "key:Up")
	assert_eq(_text(pair[0], 1, "forward"), "key:Q")


func test_fixed_keys_are_refused_with_a_reason() -> void:
	var pair: Array = await _open()
	var screen: SettingsScreen = pair[1]
	screen.start_capture("fire", 0)
	_feed(screen, KEY_F3)
	assert_eq(_text(pair[0], 0, "fire"), "key:Q")
	assert_eq(screen.message_text(), tr("bind.reserved"))


func test_mouse_and_gamepad_buttons_can_be_assigned() -> void:
	var pair: Array = await _open()
	var screen: SettingsScreen = pair[1]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	screen.start_capture("fire", 1)
	screen.capture_event(click)
	assert_eq(_text(pair[0], 0, "fire", 1), "mouse:3")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	pad.pressed = true
	screen.start_capture("back", 1)
	screen.capture_event(pad)
	assert_eq(_text(pair[0], 0, "back", 1), "pad:0:b2")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_TRIGGER_LEFT
	stick.axis_value = 0.3
	screen.start_capture("left", 1)
	screen.capture_event(stick)
	assert_true(screen.is_capturing(), "hafif eksen oynaması sayılmaz")
	stick.axis_value = 0.9
	screen.capture_event(stick)
	assert_eq(_text(pair[0], 0, "left", 1), "pad:0:a4+")


func test_reset_needs_a_second_press() -> void:
	var pair: Array = await _open()
	var screen: SettingsScreen = pair[1]
	screen.start_capture("fire", 0)
	_feed(screen, KEY_SPACE)
	screen.reset_button.pressed.emit()
	assert_eq(_text(pair[0], 0, "fire"), "key:Space")
	assert_eq(screen.reset_button.text, tr("settings.reset_confirm"))
	screen.reset_button.pressed.emit()
	assert_eq(_text(pair[0], 0, "fire"), "key:Q")
	assert_eq((pair[0] as App).settings.players[0].mode, PlayerControls.Mode.MOUSE)
	await wait_process_frames(2)


func test_mode_dependent_options_appear() -> void:
	var pair: Array = await _open()
	var screen: SettingsScreen = pair[1]
	assert_null(screen.turn_choice)
	screen.mode_choice.choose(PlayerControls.Mode.DIRECTION)
	await wait_process_frames(1)
	assert_not_null(screen.turn_choice)
	screen.turn_choice.choose(1)
	assert_false((pair[0] as App).settings.players[0].instant_turn)
	screen.mode_choice.choose(PlayerControls.Mode.MOUSE)
	await wait_process_frames(1)
	assert_null(screen.turn_choice)
	assert_not_null(screen.mouse_choice)


func test_video_access_and_audio_changes_are_saved() -> void:
	var pair: Array = await _open()
	var screen: SettingsScreen = pair[1]
	screen.show_tab(1)
	screen.sliders["audio.master"].value = 40
	screen.show_tab(2)
	screen.toggles["video.vsync"].set_on(false)
	screen.sliders["video.scale"].value = 125
	screen.show_tab(3)
	screen.toggles["access.contrast"].set_on(true)
	var saved := Settings.load_from(PATH)
	assert_almost_eq(saved.master_volume, 0.4, 1e-9)
	assert_false(saved.vsync)
	assert_almost_eq(saved.ui_scale, 1.25, 1e-9)
	assert_true(saved.high_contrast)


func test_language_change_applies_at_once() -> void:
	var pair: Array = await _open()
	var screen: SettingsScreen = pair[1]
	screen.show_tab(4)
	screen.language_choice.choose(2)
	await wait_process_frames(2)
	assert_eq(screen.tabs.button(0).text, "Controls")
	screen.language_choice.choose(1)
	await wait_process_frames(2)
	assert_eq(screen.tabs.button(0).text, "Kontroller")


func test_back_returns_to_the_menu() -> void:
	var app: App = (await _open())[0]
	await _press("ui_cancel")
	await wait_process_frames(2)
	assert_true(app.screen is MainMenu)
