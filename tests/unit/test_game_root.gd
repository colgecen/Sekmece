extends InputTestBase
## T-033: oyun döngüsü (ARCHITECTURE §3): sabit adım, ara değerleme, odak kaybında duraklama.


func _game() -> GameRoot:
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.settings_path = ""  # gerçek kullanıcı ayarına dokunma
	add_child_autofree(game)
	game.set_process(false)  # kareleri test sürer
	return game


func test_a_sixty_hertz_frame_runs_two_ticks() -> void:
	var game := _game()
	var before := game.sim.tick
	game.advance(1.0 / 60.0)
	assert_eq(game.sim.tick - before, 2)
	assert_between(game.stepper.alpha(), 0.0, 1.0)


func test_keys_reach_the_simulation() -> void:
	var game := _game()
	var tank := game.sim.tanks[0]
	var angle := tank.angle
	game._unhandled_input(_key(KEY_D, true))
	game.advance(0.05)
	assert_ne(tank.angle, angle, "P1 sağa döndü")


func test_focus_loss_pauses_and_releases_keys() -> void:
	var game := _game()
	game._unhandled_input(_key(KEY_W, true))
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var tick := game.sim.tick
	game.advance(0.5)
	assert_eq(game.sim.tick, tick, "duraklamışken adım yok")
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	game.advance(1.0 / 60.0)
	assert_eq(game.sim.tick, tick + 2, "sıçrama yok")
	assert_eq(game.router.frames[0].thrust, 0, "tuş takılı kalmaz")


func test_interpolation_blends_previous_and_current_pose() -> void:
	var tank := TankState.new()
	tank.place(1.0, 2.0, PI - 0.1)
	tank.x = 2.0
	tank.angle = -PI + 0.1
	assert_eq(Interp.position(tank.prev_x, tank.prev_y, tank.x, tank.y, 0.25), Vector2(1.25, 2.0))
	# Açı en kısa yoldan: PI sınırında geriye tam tur atmaz.
	assert_almost_eq(absf(Interp.angle(tank.prev_angle, tank.angle, 0.5)), PI, 1e-6)


func test_launch_options_parse_and_clamp() -> void:
	var cfg := Config.load_default()
	var options := LaunchOptions.parse(
		PackedStringArray(
			["--players=3", "--modes=classic,direction,mouse", "--target=5", "--seed=7K3M9QX2"]
		),
		cfg
	)
	assert_eq(options.players, 3)
	assert_eq(
		options.modes,
		[PlayerControls.Mode.CLASSIC, PlayerControls.Mode.DIRECTION, PlayerControls.Mode.MOUSE]
	)
	assert_eq(options.target, 5)
	assert_eq(options.seed_value, SeedCode.decode("7K3M9QX2"))
	var wild := LaunchOptions.parse(PackedStringArray(["--players=99", "--target=0"]), cfg)
	assert_eq([wild.players, wild.target], [4, 1])
	var none := LaunchOptions.parse(PackedStringArray(), cfg)
	assert_eq([none.players, none.target], [2, cfg.get_int("round.target_default")])
	assert_between(none.seed_value, 0, SeedCode.MAX_VALUE)


func test_main_scene_shows_a_default_sized_maze_fitted_to_the_screen() -> void:
	var game := _game()
	assert_eq(Vector2i(game.sim.walls.width, game.sim.walls.height), Vector2i(12, 7))
	assert_eq(game.maze_view.walls, game.sim.walls)
	assert_gt(game.maze_view.scale.x, 1.0)
	assert_eq(game.sim.tanks.size(), 2)


func test_round_ends_in_slow_motion_then_a_new_round_starts_at_once() -> void:
	var game := _game()
	var first := game.sim
	first.tanks[1].alive = false
	var frames := 0
	var slow_seen := false
	var longest := 0
	while game.sim == first and frames < 120:
		var start := Time.get_ticks_usec()
		game.advance(1.0 / 60.0)
		longest = maxi(longest, Time.get_ticks_usec() - start)
		slow_seen = slow_seen or game.time_scale < 1.0
		frames += 1
	assert_true(slow_seen)
	assert_between(frames, 59, 62, "yaklaşık 1 sn")
	assert_eq(game.time_scale, 1.0)
	assert_eq(game.sim.alive_count(), 2)
	assert_ne(game.sim.walls.min_x, first.walls.min_x, "yeni harita")
	gut.p("tur değişimi dahil en uzun kare: %.1f ms" % (longest / 1000.0))
	assert_lt(longest, 50000, "yükleme ekranı gerektirecek takılma yok")
