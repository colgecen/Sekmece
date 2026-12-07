extends UiTestBase
## T-058: maç sonu ekranı (SPEC §5, UI §4.5).


func _playing(target: int, bots: int = 0) -> Array:
	var app := _app()
	var setup := MatchConfig.defaults(app.config)
	setup.target = target
	setup.bots = bots
	app.start_match(setup, 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.set_process(false)
	return [app, game]


## Yalnız `survivor` kalacak şekilde diğerlerini öldürür ve bir kare ilerletir.
func _kill_all_but(game: GameRoot, survivor: int) -> void:
	for i in game.sim.tanks.size():
		game.sim.tanks[i].alive = i == survivor
	game.advance(1.0 / 60.0)


func test_deciding_hit_opens_the_screen_in_the_same_frame() -> void:
	var pair: Array = await _playing(1)
	var app: App = pair[0]
	_kill_all_but(pair[1], 0)
	assert_true((pair[1] as GameRoot).match_state.is_over(), "1 sn beklemeden")
	assert_true(app.overlay is MatchEnd)


func test_ordinary_rounds_still_play_their_slow_second() -> void:
	var pair: Array = await _playing(3)
	var game: GameRoot = pair[1]
	var first := game.sim
	_kill_all_but(game, 0)
	assert_eq(game.sim, first)
	assert_null((pair[0] as App).overlay)
	assert_lt(game.time_scale, 1.0)


func test_left_column_is_player_one_with_victory() -> void:
	var pair: Array = await _playing(1, 2)
	_kill_all_but(pair[1], 0)
	await wait_process_frames(2)
	var end := (pair[0] as App).overlay as MatchEnd
	assert_eq(end.verdict_text(), tr("end.victory"))
	assert_eq(end.verdict_color(), Tokens.WIN)
	assert_eq(end.own_name(), tr("end.you"))
	assert_eq(end.own_score(), "1")


func test_defeat_and_the_others_sorted_by_score() -> void:
	var pair: Array = await _playing(2, 2)
	var game: GameRoot = pair[1]
	game.match_state.scores = PackedInt32Array([0, 0, 1, 1])
	_kill_all_but(game, 3)
	await wait_process_frames(2)
	var end := (pair[0] as App).overlay as MatchEnd
	assert_eq(end.verdict_text(), tr("end.defeat"))
	assert_eq(end.verdict_color(), Tokens.LOSE)
	assert_eq(
		end.other_rows(),
		[
			[tr("bot.name") % 2, "2"],
			[tr("bot.name") % 1, "1"],
			[tr("setup.player") % 2, "0"],
		]
	)


func test_three_buttons_with_play_again_focused_and_replay_disabled() -> void:
	var pair: Array = await _playing(1)
	_kill_all_but(pair[1], 0)
	await wait_process_frames(2)
	var end := (pair[0] as App).overlay as MatchEnd
	assert_eq((_focused() as Button).text, tr("end.again"), "girdi hemen etkin")
	assert_true(_button(end, tr("end.watch")).disabled, "tekrar T-081'de")
	assert_not_null(_button(end, tr("end.menu")))


func test_dimming_takes_at_most_a_tenth_of_a_second() -> void:
	assert_lte(MatchEnd.FADE_SECONDS, 0.1)
	var pair: Array = await _playing(1)
	_kill_all_but(pair[1], 0)
	await wait_seconds(0.15)
	var end := (pair[0] as App).overlay as MatchEnd
	assert_almost_eq(end.dim_alpha(), Tokens.DIM, 1e-3)


func test_animations_keep_playing_behind_the_screen() -> void:
	var pair: Array = await _playing(1)
	var game: GameRoot = pair[1]
	game._unhandled_input(_key(KEY_Q, true))
	_kill_all_but(game, 0)
	assert_gt(game.board.effects.active, 0)
	var tick := game.sim.tick
	game.advance(2.0)
	assert_eq(game.board.effects.active, 0, "duman dağılır")
	assert_eq(game.sim.tick, tick, "oyun ilerlemez")


func test_play_again_and_main_menu() -> void:
	var pair: Array = await _playing(1)
	var app: App = pair[0]
	_kill_all_but(pair[1], 0)
	await wait_process_frames(2)
	_button(app.overlay, tr("end.again")).pressed.emit()
	await wait_process_frames(2)
	var again := app.screen as GameRoot
	assert_ne(again, pair[1])
	assert_null(app.overlay)
	assert_eq(again.match_state.target, 1)
	assert_false(again.match_state.is_over())
	again.set_process(false)
	_kill_all_but(again, 1)
	await wait_process_frames(2)
	_button(app.overlay, tr("end.menu")).pressed.emit()
	await wait_process_frames(2)
	assert_true(app.screen is MainMenu)
	assert_null(app.overlay)
