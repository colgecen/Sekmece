extends InputTestBase
## T-030: klasik mod eşlemesi (CONTROLS §2.1, §3) ve basış kenarı.


func _classic() -> InputRouter:
	return _router([PlayerControls.Mode.CLASSIC, PlayerControls.Mode.CLASSIC])


func test_default_keys_drive_player_one_and_two_independently() -> void:
	var router := _classic()
	router.handle_event(_key(KEY_W, true))
	router.handle_event(_key(KEY_A, true))
	router.handle_event(_key(KEY_DOWN, true))
	router.handle_event(_key(KEY_RIGHT, true))
	var frames := router.sample()
	assert_eq([frames[0].thrust, frames[0].turn], [1, -1], "P1: ileri + sola")
	assert_eq([frames[1].thrust, frames[1].turn], [-1, 1], "P2: geri + sağa")


func test_opposite_keys_cancel() -> void:
	var router := _classic()
	for code: Key in [KEY_W, KEY_S, KEY_A, KEY_D]:
		router.handle_event(_key(code, true))
	var frames := router.sample()
	assert_eq([frames[0].thrust, frames[0].turn], [0, 0])


func test_release_stops() -> void:
	var router := _classic()
	router.handle_event(_key(KEY_W, true))
	router.sample()
	router.handle_event(_key(KEY_W, false))
	assert_eq(router.sample()[0].thrust, 0)


func test_fire_is_pressed_for_one_tick_then_held() -> void:
	var router := _classic()
	router.handle_event(_key(KEY_Q, true))
	var first := router.sample()[0]
	assert_true(first.fire_pressed)
	assert_true(first.fire)
	var second := router.sample()[0]
	assert_false(second.fire_pressed)
	assert_true(second.fire)


func test_tap_shorter_than_a_frame_is_not_lost() -> void:
	var router := _classic()
	router.handle_event(_key(KEY_Q, true))
	router.handle_event(_key(KEY_Q, false))
	assert_true(router.sample()[0].fire_pressed)
	assert_false(router.sample()[0].fire)


func test_key_repeat_does_not_press_again() -> void:
	var router := _classic()
	router.handle_event(_key(KEY_Q, true))
	router.sample()
	var echo := _key(KEY_Q, true)
	echo.echo = true
	router.handle_event(echo)
	assert_false(router.sample()[0].fire_pressed)


func test_player_two_fires_with_right_shift_only() -> void:
	var router := _classic()
	router.handle_event(_key(KEY_SHIFT, true, KEY_LOCATION_LEFT))
	assert_false(router.sample()[1].fire)
	router.handle_event(_key(KEY_SHIFT, true, KEY_LOCATION_RIGHT))
	assert_true(router.sample()[1].fire_pressed)


func test_release_all_clears_held_keys() -> void:
	var router := _classic()
	router.handle_event(_key(KEY_W, true))
	router.release_all()
	assert_eq(router.sample()[0].thrust, 0, "odak kaybında takılı tuş kalmaz")


func test_back_key_reverses_without_turning_the_tank() -> void:
	# Yönlendirici -> çekirdek uçtan uca; hız balance.json'dan (geri 1.0 hücre/sn).
	var cfg := Config.load_default()
	var maze := Maze.from_seed(Vector2i(6, 4), 1, cfg.get_float_pair("grid.wall_removal_ratio"))
	var sim := Simulation.new(cfg, MazeWalls.build(maze, cfg.get_float("grid.wall_thickness")), 1)
	sim.add_tank(2.5, 2.5, 0.0)
	var router := _classic()
	router.handle_event(_key(KEY_S, true))
	for tick in 12:
		sim.step(router.sample())
	assert_eq(sim.tanks[0].angle, 0.0, "yüz dönmez")
	assert_almost_eq(sim.tanks[0].x, 2.5 - cfg.get_float("tank.speed_backward") * 0.1, 1e-9)
