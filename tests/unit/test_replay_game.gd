extends UiTestBase
## T-080: oyunun kaydettiği tur, oynatılınca aslının aynısıdır.


func _playing(humans: int, bots: int, preset: String = "classic") -> GameRoot:
	var app := _app()
	var setup := MatchConfig.defaults(app.config)
	setup.humans = humans
	setup.bots = bots
	setup.preset = preset
	setup.difficulty = "hard"
	setup.size = "small"
	app.start_match(setup, 21)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.set_process(false)
	return game


## Tur bitene dek ilerletir (bot duran oyuncuyu vurur).
func _finish_one_round(game: GameRoot) -> bool:
	var first := game.round_number
	for frame in 3600:
		game.advance(1.0 / 30.0)
		if game.round_number != first:
			return true
	return false


func test_the_finished_round_is_kept_and_replays_exactly() -> void:
	var game: GameRoot = await _playing(1, 1, "chaos")
	assert_null(game.last_replay)
	# Dönüş stili turun ortasında değişse de kayıt bunu bilir.
	for frame in 20:
		game.advance(1.0 / 30.0)
	game.sim.tanks[0].instant_turn = not game.sim.tanks[0].instant_turn
	assert_true(_finish_one_round(game))
	var replay := game.last_replay
	assert_not_null(replay)
	assert_gt(replay.ticks, 20)
	assert_eq(replay.bots, PackedStringArray(["", "hard"]))
	var player := ReplayPlayer.new(Replay.from_bytes(replay.to_bytes()), game.config)
	while not player.finished():
		player.step()
	assert_true(player.matches())


func test_every_round_gets_its_own_recording() -> void:
	var game: GameRoot = await _playing(1, 1)
	_finish_one_round(game)
	var first := game.last_replay
	_finish_one_round(game)
	assert_ne(game.last_replay, first)
	assert_ne(game.last_replay.seed_value, first.seed_value)
