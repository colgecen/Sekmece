extends UiTestBase
## T-091: son ölümde 1.0 sn ağır çekim (0.3x) ve 0.25 sn sarsıntı; ayarlar kapatır.

const FRAME := 1.0 / 60.0


func _playing(tanks: int = 3, target: int = 10) -> Array:
	var app := _app()
	var setup := _two_humans(app)
	setup.humans = tanks
	setup.target = target
	app.start_match(setup, 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.set_process(false)
	return [app, game]


## Tankı çekirdeğin kendi yoluyla (olayla) öldürür: bir sonraki adımda olay görülür.
func _kill_by_bullet(game: GameRoot, victim: int) -> void:
	var tank := game.sim.tanks[victim]
	game.sim.bullets.spawn(tank.x, tank.y, 0.001, 0.0, victim)
	game.sim.bullets.age[game.sim.bullets.count - 1] = 100
	game.advance(FRAME)


func test_shake_lasts_a_quarter_second_and_dies_down() -> void:
	var shake := ScreenShake.new(Config.load_default())
	assert_eq(shake.advance(FRAME), Vector2.ZERO, "başlamadan durur")
	shake.start()
	var early := 0.0
	var late := 0.0
	var frames := 0
	while shake.active():
		var offset := shake.advance(1.0 / 240.0)
		assert_lte(offset.length(), 0.02 + 1e-9)
		if frames < 20:
			early = maxf(early, offset.length())
		elif frames >= 40:
			late = maxf(late, offset.length())
		frames += 1
	assert_almost_eq(frames / 240.0, 0.25, 0.01)
	assert_gt(early, 0.008)
	assert_lt(late, early, "azalan")
	assert_eq(shake.advance(FRAME), Vector2.ZERO)


func test_only_the_last_death_shakes_the_board() -> void:
	var game: GameRoot = (await _playing())[1]
	var rest := game.maze_view.position
	_kill_by_bullet(game, 2)
	assert_eq(game.sim.alive_count(), 2)
	assert_eq(game.maze_view.position, rest, "iki tank kaldıysa sarsıntı yok")
	_kill_by_bullet(game, 1)
	assert_eq(game.sim.alive_count(), 1)
	var moved := 0.0
	for frame in 10:
		game.advance(FRAME)
		moved = maxf(moved, game.maze_view.position.distance_to(rest))
	assert_gt(moved, 0.5)
	for frame in 10:
		game.advance(FRAME)
	assert_eq(game.maze_view.position, rest, "0.25 sn sonra yerinde")


func test_the_round_ends_after_one_real_second_at_0_3_speed() -> void:
	var game: GameRoot = (await _playing(2))[1]
	_kill_by_bullet(game, 1)
	assert_almost_eq(game.time_scale, 0.3, 1e-9)
	var first := game.sim
	var seconds := FRAME
	while game.sim == first and seconds < 3.0:
		game.advance(FRAME)
		seconds += FRAME
	assert_almost_eq(seconds, 1.0, 0.1)
	assert_eq(game.time_scale, 1.0)


func test_both_can_be_switched_off() -> void:
	var pair: Array = await _playing(2)
	var app: App = pair[0]
	var game: GameRoot = pair[1]
	app.settings.screen_shake = false
	app.settings.slow_motion = false
	game.apply_settings()
	var rest := game.maze_view.position
	_kill_by_bullet(game, 1)
	assert_eq(game.time_scale, 1.0)
	for frame in 12:
		game.advance(FRAME)
		assert_eq(game.maze_view.position, rest)


func test_the_match_deciding_hit_shakes_too() -> void:
	var game: GameRoot = (await _playing(2, 1))[1]
	var rest := game.maze_view.position
	_kill_by_bullet(game, 1)
	assert_true(game.match_state.is_over())
	var moved := 0.0
	for frame in 10:
		game.advance(FRAME)
		moved = maxf(moved, game.maze_view.position.distance_to(rest))
	assert_gt(moved, 0.5)


func test_shaking_does_not_move_the_mouse_aim() -> void:
	var game: GameRoot = (await _playing(2))[1]
	var view := game.maze_view
	var screen := Vector2(400.0, 300.0)
	var before := view.cell_at(screen)
	view.set_shake(Vector2(0.02, -0.02))
	assert_eq(view.cell_at(screen), before)
	assert_ne(view.to_local(screen), before)
