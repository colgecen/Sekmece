extends UiTestBase
## T-055: maç ayarları ekranı (UI §4.2) ve oyunun bu ayarları kullanması.


func _setup_screen() -> Array:
	var app := _app()
	app.settings.last_match = _two_humans(app).to_dict()
	app.show_screen(&"setup")
	await wait_process_frames(2)
	return [app, app.screen as MatchSetup]


func test_opens_with_defaults_and_start_enabled() -> void:
	var pair: Array = await _setup_screen()
	var screen: MatchSetup = pair[1]
	assert_not_null(screen)
	assert_eq(screen.dial.value(), 10)
	assert_false(screen.start_button.disabled)
	assert_eq(screen.preview.walls().width, 12)


func test_preset_buttons_fill_the_dial_and_follow_it() -> void:
	var screen: MatchSetup = (await _setup_screen())[1]
	screen.target_presets.choose(2)
	assert_eq(screen.dial.value(), 20)
	screen.dial.set_value(21)
	assert_eq(screen.target_presets.selected, -1, "eşleşme yoksa hiçbiri seçili değil")
	screen.dial.set_value(5)
	assert_eq(screen.target_presets.selected, 0)


func test_size_choice_updates_the_preview() -> void:
	var screen: MatchSetup = (await _setup_screen())[1]
	screen.size_choice.choose(3)
	assert_eq(screen.preview.walls().width, 28)
	screen.size_choice.choose(4)
	assert_true(screen.custom_row.visible)
	screen.width_stepper.set_value(9)
	assert_eq(screen.preview.walls().width, 9)


func test_map_code_drives_the_preview_and_bad_codes_block_start() -> void:
	var screen: MatchSetup = (await _setup_screen())[1]
	screen.seed_field.text = "7K3M-9QX2"
	screen.seed_field.text_changed.emit(screen.seed_field.text)
	var shown := screen.preview.walls()
	var cfg := Config.load_default()
	var maze := Maze.from_seed(
		Vector2i(12, 7), SeedCode.decode("7K3M9QX2"), cfg.get_float_pair("grid.wall_removal_ratio")
	)
	assert_eq(shown.min_x, MazeWalls.build(maze, 0.07).min_x, "önizleme = oynanacak harita")
	screen.seed_field.text = "12"
	screen.seed_field.text_changed.emit("12")
	assert_true(screen.start_button.disabled)
	assert_eq(screen.warning_text(), tr("setup.seed_invalid"))


func test_players_and_bots_respect_the_total_of_eight() -> void:
	var screen: MatchSetup = (await _setup_screen())[1]
	screen.bot_stepper.set_value(7)
	assert_true(screen.start_button.disabled)
	assert_eq(screen.warning_text(), tr("setup.too_many"))
	screen.bot_stepper.set_value(6)
	assert_false(screen.start_button.disabled)
	screen.add_player_button.pressed.emit()
	assert_eq(screen.player_rows(), 3)
	assert_true(screen.start_button.disabled)


func test_removing_players_down_to_one_without_bots_blocks_start() -> void:
	var screen: MatchSetup = (await _setup_screen())[1]
	screen.remove_player()
	assert_eq(screen.player_rows(), 1)
	assert_eq(screen.warning_text(), tr("setup.too_few"))


func test_start_saves_choices_and_runs_that_match() -> void:
	var pair: Array = await _setup_screen()
	var app: App = pair[0]
	var screen: MatchSetup = pair[1]
	screen.dial.set_value(3)
	screen.size_choice.choose(0)
	screen.bot_stepper.set_value(2)
	screen.mode_choices[1].choose(PlayerControls.Mode.DIRECTION)
	screen.choose_color(0, TankPalette.COLORS[9])
	screen.start_button.pressed.emit()
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	assert_not_null(game)
	assert_eq(game.sim.tanks.size(), 4)
	assert_eq(Vector2i(game.sim.walls.width, game.sim.walls.height), Vector2i(8, 5))
	assert_eq(game.match_state.target, 3)
	assert_eq(game.router.players.size(), 2)
	assert_eq(game.router.players[1].mode, PlayerControls.Mode.DIRECTION)
	assert_eq(game.board.tank_views[0].color, TankPalette.COLORS[9])
	assert_eq(app.settings.last_match.target, 3)
	assert_eq(app.settings.players[1].mode, PlayerControls.Mode.DIRECTION)
	# Harita rastgele: bot dönebilir, yürüyebilir ya da ateş edebilir; birkaç saniyede biri olur.
	game.set_process(false)
	var acted := false
	for frame in 180:
		game.advance(1.0 / 60.0)
		var input: InputFrame = game._inputs[2]
		acted = acted or input.turn != 0 or input.thrust != 0 or input.fire
	assert_true(acted, "botlar oynar")


func test_first_visit_offers_one_player_against_one_bot() -> void:
	var app := _app()
	app.show_screen(&"setup")
	await wait_process_frames(2)
	var screen := app.screen as MatchSetup
	assert_eq(screen.player_rows(), 1)
	assert_eq(screen.bot_stepper.value, 1)
	assert_false(screen.start_button.disabled)


func test_escape_goes_back_to_the_menu() -> void:
	var app: App = (await _setup_screen())[0]
	await _press("ui_cancel")
	await wait_process_frames(2)
	assert_true(app.screen is MainMenu)


func test_keyboard_can_reach_the_start_button() -> void:
	var screen: MatchSetup = (await _setup_screen())[1]
	var seen := {}
	for i in 40:
		seen[_focused()] = true
		await _press("ui_focus_next")
	assert_true(seen.has(screen.start_button))
	assert_true(seen.has(screen.dial))
	assert_true(seen.has(screen.bot_stepper))
