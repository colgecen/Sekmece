extends InputTestBase
## T-037: skor şeridi ve maç akışı; metinler çeviri anahtarlarından.


func _game() -> GameRoot:
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.settings_path = ""  # gerçek kullanıcı ayarına dokunma
	add_child_autofree(game)
	game.set_process(false)
	return game


## `winner` hayatta kalacak şekilde turu bitirir.
func _finish_round(game: GameRoot, winner: int) -> void:
	var sim := game.sim
	for i in sim.tanks.size():
		sim.tanks[i].alive = i == winner
	for frame in 120:
		if game.sim != sim or game.match_state.is_over():
			return
		game.advance(1.0 / 60.0)


func test_translations_are_loaded() -> void:
	for key in ["hud.round", "hud.goal", "setup.player", "end.victory", "end.defeat"]:
		assert_ne(tr(key), key, key)


func test_score_strip_follows_the_match() -> void:
	var game := _game()
	assert_eq(game.hud.score_text(0), "0")
	_finish_round(game, 1)
	assert_eq([game.hud.score_text(0), game.hud.score_text(1)], ["0", "1"])
	assert_eq(game.hud.round_text(), tr("hud.round") % 2)
	assert_eq(game.hud.goal_text(), tr("hud.goal") % game.match_state.target)


func test_match_end_stops_play_and_announces_the_winner() -> void:
	var game := _game()
	game.match_state = MatchState.new(game.config, 2, 1)
	watch_signals(game)
	_finish_round(game, 0)
	assert_true(game.match_state.is_over())
	assert_signal_emitted_with_parameters(game, "match_finished", [0])
	var tick := game.sim.tick
	game.advance(0.1)
	assert_eq(game.sim.tick, tick, "maç bitince oyun durur")


func test_maze_leaves_room_for_the_strip() -> void:
	var game := _game()
	var top := game.maze_view.position.y - 0.035 * game.maze_view.scale.y
	assert_gte(top, Tokens.HUD_HEIGHT, "harita şeridin altında")
