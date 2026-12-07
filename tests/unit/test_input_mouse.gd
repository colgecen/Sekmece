extends InputTestBase
## T-032: fare modu (CONTROLS §2.3): bağımsız kule, WASD, sağ tıkla git, tek fare = tek oyuncu.

const DT := 1.0 / 120.0


func _button(button: MouseButton, down: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	return event


func _maze(size: Vector2i, seed_value: int) -> Maze:
	var ratio := Config.load_default().get_float_pair("grid.wall_removal_ratio")
	return Maze.from_seed(size, seed_value, ratio)


func _sim(maze: Maze, x: float, y: float) -> Simulation:
	var cfg := Config.load_default()
	var walls := MazeWalls.build(maze, cfg.get_float("grid.wall_thickness"))
	var sim := Simulation.new(cfg, walls, 1)
	sim.add_tank(x, y, 0.0)
	return sim


func test_turret_follows_the_mouse_while_hull_follows_movement() -> void:
	var router := _router([PlayerControls.Mode.MOUSE])
	var sim := _sim(_maze(Vector2i(12, 7), 2), 2.5, 2.5)
	router.handle_event(_key(KEY_S, true))
	router.set_mouse(2.5, -10.0)
	sim.step(router.sample(sim.tanks))
	var tank := sim.tanks[0]
	assert_almost_eq(tank.angle, PI / 2.0, 1e-9, "gövde güneye")
	assert_almost_eq(tank.turret_angle, -PI / 2.0, 1e-3, "kule kuzeydeki fareye")


func test_bullet_leaves_along_the_turret() -> void:
	var router := _router([PlayerControls.Mode.MOUSE])
	var sim := _sim(Maze.new(1, 1), 0.5, 0.5)
	router.set_mouse(-5.0, 0.5)
	router.handle_event(_button(MOUSE_BUTTON_LEFT, true))
	sim.step(router.sample(sim.tanks))
	assert_eq(sim.bullets.count, 1, "sol tık ateş eder")
	# Gövde doğuya (0), kule batıya: mermi kule yönünde çıkar.
	assert_almost_eq(sim.bullets.vx[0], -3.5, 1e-3)
	assert_lt(sim.bullets.x[0], 0.5)
	assert_almost_eq(sim.tanks[0].angle, 0.0, 1e-9)


func test_aim_is_quantised_to_16_bits() -> void:
	# Tekrar dosyası nişanı u16 saklar (ARCHITECTURE §5): sim de aynı değeri görmeli.
	var router := _router([PlayerControls.Mode.MOUSE])
	var sim := _sim(_maze(Vector2i(12, 7), 2), 2.5, 2.5)
	router.set_mouse(5.0, 3.3)
	var aim := router.sample(sim.tanks)[0].aim_angle
	var steps := aim / TAU * 65536.0
	assert_almost_eq(steps, roundf(steps), 1e-6)
	assert_almost_eq(aim, atan2(0.8, 2.5), TAU / 65536.0)


func test_without_mouse_position_turret_matches_hull() -> void:
	var router := _router([PlayerControls.Mode.MOUSE])
	var sim := _sim(_maze(Vector2i(12, 7), 2), 2.5, 2.5)
	router.handle_event(_key(KEY_S, true))
	sim.step(router.sample(sim.tanks))
	assert_eq(sim.tanks[0].turret_angle, sim.tanks[0].angle)


func test_only_one_player_gets_the_mouse() -> void:
	var router := _router([PlayerControls.Mode.MOUSE, PlayerControls.Mode.MOUSE])
	assert_eq(router.mouse_player, 0)
	# Mod değiştirilmez (ayar dosyasına yazılırdı); fare yalnız birine bağlanır.
	assert_eq(router.players[1].mode, PlayerControls.Mode.MOUSE)
	router.set_mouse(9.0, 9.0)
	router.handle_event(_button(MOUSE_BUTTON_LEFT, true))
	var tanks: Array[TankState] = [TankState.new(), TankState.new()]
	var frames := router.sample(tanks)
	assert_true(frames[0].fire)
	assert_false(frames[1].fire, "tık yalnız fare sahibinin")
	assert_true(is_nan(frames[1].aim_angle))


func test_right_click_drives_to_the_clicked_cell() -> void:
	var rng := Pcg32.new(12)
	var failures: Array[String] = []
	for map_seed in 60:
		var maze := _maze(Vector2i(12, 7), map_seed)
		var router := _router([PlayerControls.Mode.MOUSE])
		router.players[0].click_to_move = true
		router.set_maze(maze)
		var sim := _sim(maze, rng.next_bounded(12) + 0.5, rng.next_bounded(7) + 0.5)
		var goal := Vector2(rng.next_bounded(12) + 0.5, rng.next_bounded(7) + 0.5)
		router.set_mouse(goal.x, goal.y)
		router.handle_event(_button(MOUSE_BUTTON_RIGHT, true))
		router.handle_event(_button(MOUSE_BUTTON_RIGHT, false))
		for tick in 2400:
			sim.step(router.sample(sim.tanks))
		var tank := sim.tanks[0]
		var off := maxf(absf(tank.x - goal.x), absf(tank.y - goal.y))
		if off > 0.15 or absf(tank.vx) + absf(tank.vy) > 1e-6:
			failures.append("map=%d hedef=%s son=(%.2f, %.2f)" % [map_seed, goal, tank.x, tank.y])
	assert_eq(failures.size(), 0, "%s" % [failures.slice(0, 5)])


func test_flow_field_reaches_every_cell_and_reuses_buffers() -> void:
	var flow := FlowField.new()
	var failures := 0
	for map_seed in 50:
		var maze := _maze(Vector2i(18, 10), map_seed)
		flow.build(maze, Vector2i(map_seed % 18, map_seed % 10))
		for cell in 180:
			@warning_ignore("integer_division")
			var at := Vector2i(cell % 18, cell / 18)
			var steps := 0
			while flow.distance(at) > 0 and steps < 200:
				at = flow.next_cell(at)
				steps += 1
			if flow.distance(at) != 0:
				failures += 1
	assert_eq(failures, 0)


func test_piloting_a_missile_keeps_the_movement_keys_in_click_to_move() -> void:
	var router := _router([PlayerControls.Mode.MOUSE])
	router.players[0].click_to_move = true
	var sim := _sim(Maze.new(1, 1), 0.5, 0.5)
	sim.tanks[0].weapon = Weapon.Kind.RC
	router.handle_event(_key(KEY_D, true))
	assert_eq(router.sample(sim.tanks)[0].move_x, 0, "füze yokken tuşlar sürmez")
	sim.tanks[0].remote = 0
	assert_eq(router.sample(sim.tanks)[0].move_x, 1)
