extends InputTestBase
## T-031: yön modu (CONTROLS §2.2): 8 yön, karşıt iptali, anında ve akıcı dönüş.

const DT := 1.0 / 120.0


func _direction() -> InputRouter:
	return _router([PlayerControls.Mode.DIRECTION])


func _open_sim(instant: bool, angle: float = 0.0) -> Simulation:
	var cfg := Config.load_default()
	var maze := Maze.new(8, 8)
	for y in 8:
		for x in range(1, 8):
			maze.set_vertical_wall(x, y, false)
	for y in range(1, 8):
		for x in 8:
			maze.set_horizontal_wall(x, y, false)
	var sim := Simulation.new(cfg, MazeWalls.build(maze, cfg.get_float("grid.wall_thickness")), 1)
	sim.add_tank(4.0, 4.0, angle)
	sim.tanks[0].instant_turn = instant
	return sim


func test_eight_directions_map_to_screen_headings() -> void:
	# [tuşlar, derece]: ekran koordinatı, güney +y, açı saat yönünde artar.
	var table: Array = [
		[[KEY_D], 0.0],
		[[KEY_D, KEY_S], 45.0],
		[[KEY_S], 90.0],
		[[KEY_S, KEY_A], 135.0],
		[[KEY_A], 180.0],
		[[KEY_A, KEY_W], -135.0],
		[[KEY_W], -90.0],
		[[KEY_W, KEY_D], -45.0],
	]
	for row: Array in table:
		var router := _direction()
		var sim := _open_sim(true, 1.0)
		for code: Key in row[0]:
			router.handle_event(_key(code, true))
		sim.step(router.sample())
		var tank := sim.tanks[0]
		var expected := deg_to_rad(row[1])
		assert_almost_eq(angle_difference(tank.angle, expected), 0.0, 1e-9, "%s" % [row])
		# Anında modda hareket aynı tick'te yeni yöne başlar.
		var speed := Config.load_default().get_float("tank.speed_forward")
		assert_almost_eq(tank.x, 4.0 + cos(expected) * speed * DT, 1e-9, "%s x" % [row])
		assert_almost_eq(tank.y, 4.0 + sin(expected) * speed * DT, 1e-9, "%s y" % [row])


func test_opposite_keys_cancel_and_heading_is_kept() -> void:
	var router := _direction()
	var sim := _open_sim(true, 1.0)
	for code: Key in [KEY_W, KEY_S, KEY_A, KEY_D]:
		router.handle_event(_key(code, true))
	var frame := router.sample()[0]
	assert_eq([frame.move_x, frame.move_y, frame.turn, frame.thrust], [0, 0, 0, 0])
	for tick in 10:
		sim.step(router.frames)
	assert_eq([sim.tanks[0].x, sim.tanks[0].angle], [4.0, 1.0], "durur, yönü korur")


func test_smooth_turn_rotates_at_the_turn_rate_and_slows_by_cosine() -> void:
	var router := _direction()
	var sim := _open_sim(false, 0.0)
	router.handle_event(_key(KEY_S, true))
	sim.step(router.sample())
	var config := Config.load_default()
	var speed := config.get_float("tank.speed_forward")
	var step := deg_to_rad(config.get_float("tank.turn_rate_deg")) * DT
	var tank := sim.tanks[0]
	assert_almost_eq(tank.angle, step, 1e-12, "tick başına dönüş hızı / 120")
	var expected_speed := speed * cos(PI / 2.0 - step)
	# Vector2 32-bit olduğundan hız büyüklüğü elle (64-bit) hesaplanır.
	assert_almost_eq(sqrt(tank.vx * tank.vx + tank.vy * tank.vy), expected_speed, 1e-9)
	for tick in 120:
		sim.step(router.sample())
	assert_almost_eq(tank.angle, PI / 2.0, 1e-9, "hedefte durur, aşmaz")
	assert_almost_eq(tank.vy, speed, 1e-9, "hizalanınca tam hız")


func test_smooth_turn_takes_the_short_way_and_waits_when_facing_back() -> void:
	var router := _direction()
	var sim := _open_sim(false, deg_to_rad(170.0))
	router.handle_event(_key(KEY_D, true))
	router.handle_event(_key(KEY_S, true))
	sim.step(router.sample())
	# Hedef 45 derece: 170'ten kısa yol azalarak.
	assert_lt(sim.tanks[0].angle, deg_to_rad(170.0))
	assert_eq(sim.tanks[0].x, 4.0, "125 derece sapmada hız 0 (cos < 0)")
