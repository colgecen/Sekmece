extends TankTestBase
## S-TNK-1 (sızma yok), S-TNK-2 (kayma), S-TNK-3 (köşede takılma yok) ve temel hareket.

const MAZES := 200
const SECONDS := 60


func test_forward_speed_and_reverse_without_turning() -> void:
	var walls := _box(Vector2i(12, 7))
	var physics := _physics()
	var tank := _tank(6.0, 3.5, 0.0)
	var forward := _config().get_float("tank.speed_forward")
	var backward := _config().get_float("tank.speed_backward")
	for tick in 120:
		physics.move(tank, _frame(1), walls, DT)
	assert_almost_eq(tank.x, 6.0 + forward, 1e-9, "ileri hız (hücre/sn)")
	for tick in 120:
		physics.move(tank, _frame(-1), walls, DT)
	assert_almost_eq(tank.x, 6.0 + forward - backward, 1e-9, "geri hız (hücre/sn)")
	assert_eq(tank.angle, 0.0, "geri giderken yüz dönmez")
	assert_eq(tank.y, 3.5)


func test_turn_rate_and_direction() -> void:
	var walls := _box(Vector2i(12, 7))
	var physics := _physics()
	var tank := _tank(6.0, 3.5, 0.0)
	# Çeyrek tur ve tam tur için gereken tick, dönüş hızından hesaplanır.
	var per_tick := _config().get_float("tank.turn_rate_deg") * DT
	var quarter := roundi(90.0 / per_tick)
	for tick in quarter:
		physics.move(tank, _frame(0, 1), walls, DT)
	# +1 = sağa (ekranda saat yönü, açı artar).
	assert_almost_eq(tank.angle, PI / 2.0, 1e-9)
	assert_almost_eq(tank.turret_angle, tank.angle, 1e-12)
	for tick in quarter * 4:
		physics.move(tank, _frame(0, -1), walls, DT)
	assert_almost_eq(tank.angle, PI / 2.0, 1e-9, "dört çeyrek sola = tam tur")


func test_previous_pose_is_kept_for_interpolation() -> void:
	var walls := _box(Vector2i(12, 7))
	var physics := _physics()
	var tank := _tank(6.0, 3.5, 0.0)
	physics.move(tank, _frame(1, 1), walls, DT)
	assert_eq(tank.prev_x, 6.0)
	assert_eq(tank.prev_angle, 0.0)
	assert_gt(tank.x, tank.prev_x)


func test_random_driving_never_embeds_the_tank_in_a_wall() -> void:
	var rng := Pcg32.new(101)
	var failures: Array[String] = []
	var physics := _physics()
	var travelled := 0.0
	var ratio := _config().get_float_pair("grid.wall_removal_ratio")
	for map_seed in MAZES:
		var maze := Maze.from_seed(Vector2i(12, 7), map_seed, ratio)
		var walls := MazeWalls.build(maze, _thickness())
		var tank := _tank(
			rng.next_bounded(12) + 0.5, rng.next_bounded(7) + 0.5, rng.next_float() * TAU
		)
		var input := _frame(1)
		var hold := 0
		var cell := Vector2i(floori(tank.x), floori(tank.y))
		for tick in SECONDS * 120:
			if hold == 0:
				hold = 5 + rng.next_bounded(90)
				input.turn = rng.next_bounded(3) - 1
				# Çoğunlukla ileri: duvarlara sık yaslansın.
				input.thrust = [1, 1, 1, -1, 0][rng.next_bounded(5)]
			hold -= 1
			physics.move(tank, input, walls, DT)
			travelled += absf(tank.x - tank.prev_x) + absf(tank.y - tank.prev_y)
			var now := Vector2i(floori(tank.x), floori(tank.y))
			if now != cell:
				if _crossed_a_wall(maze, cell, now):
					failures.append("map=%d tick=%d duvardan geçti" % [map_seed, tick])
					break
				cell = now
			# Her tick'te tam denetim pahalıdır; gömülme kalıcı olduğundan 3 tick'te bir yeter.
			if tick % 3 == 0 and _embedded(walls, tank):
				failures.append(
					"map=%d tick=%d gömüldü (%f, %f)" % [map_seed, tick, tank.x, tank.y]
				)
				break
	gut.p("toplam yol=%.0f hücre, geri alınan adım=%d" % [travelled, physics.reverts])
	assert_eq(failures.size(), 0, "%s" % [failures.slice(0, 5)])
	assert_gt(travelled, MAZES * 10.0, "tanklar gerçekten dolaşmalı")


## Merkez komşu hücreye geçtiyse aradaki duvar açık olmalı.
func _crossed_a_wall(maze: Maze, from: Vector2i, to: Vector2i) -> bool:
	var step := to - from
	if absi(step.x) > 1 or absi(step.y) > 1:
		return true
	if step.x != 0 and step.y != 0:
		# Izgara noktasından çapraz geçiş: iki L yolundan biri açık olmalı.
		var via_x := Vector2i(to.x, from.y)
		var via_y := Vector2i(from.x, to.y)
		return (
			(_crossed_a_wall(maze, from, via_x) or _crossed_a_wall(maze, via_x, to))
			and (_crossed_a_wall(maze, from, via_y) or _crossed_a_wall(maze, via_y, to))
		)
	if step.x != 0:
		return maze.has_vertical_wall(maxi(from.x, to.x), from.y)
	return maze.has_horizontal_wall(from.x, maxi(from.y, to.y))


func test_driving_diagonally_into_a_wall_slides_along_it() -> void:
	var walls := _box(Vector2i(20, 7))
	var physics := _physics()
	for degrees: float in [30.0, 45.0, 60.0]:
		var tank := _tank(2.0, 6.5, deg_to_rad(degrees))
		for tick in 60:
			physics.move(tank, _frame(1), walls, DT)
		var from_x := tank.x
		for tick in 120:
			physics.move(tank, _frame(1), walls, DT)
		var share := (tank.x - from_x) / _config().get_float("tank.speed_forward")
		gut.p("%d derece: teğet hız oranı %.3f" % [degrees, share])
		assert_almost_eq(share, cos(deg_to_rad(degrees)), 0.01, "teğet bileşen aynen korunur")
		assert_false(_embedded(walls, tank))


func test_sliding_past_the_end_of_a_wall_does_not_snag() -> void:
	# y=3 çizgisinde x 1..4 arası duvar: üstünden 45 derece yaslanıp ucunu dönerek geçmeli.
	var walls := _box(Vector2i(10, 7), [["h", 1, 3], ["h", 2, 3], ["h", 3, 3]])
	var physics := _physics()
	var tank := _tank(2.5, 2.6, deg_to_rad(45.0))
	var start_x := tank.x
	var start_y := tank.y
	for tick in 240:
		physics.move(tank, _frame(1), walls, DT)
		assert_false(_embedded(walls, tank), "tick=%d" % tick)
	var progress := ((tank.x - start_x) + (tank.y - start_y)) * sqrt(0.5)
	gut.p("duvar ucu: 2 sn'de ilerleme %.2f hücre, son (%.2f, %.2f)" % [progress, tank.x, tank.y])
	assert_gt(tank.x, 4.1, "duvarın ucunu geçmeli")
	assert_gt(tank.y, 3.0 + _thickness() / 2.0, "merkez duvarın öbür yanına geçmeli")
	assert_gt(progress, 1.5, "hızın en az yarısı korunmalı (3 hücrelik serbest yolda)")


func test_sliding_along_a_long_wall_with_junctions_does_not_snag() -> void:
	# Duvarın arkasındaki dik parçalar (T birleşimleri) önde pürüz yaratmamalı.
	var walls := _box(
		Vector2i(12, 4),
		[
			["h", 0, 2],
			["h", 1, 2],
			["h", 2, 2],
			["h", 3, 2],
			["h", 4, 2],
			["h", 5, 2],
			["h", 6, 2],
			["h", 7, 2],
			["v", 2, 2],
			["v", 4, 2],
			["v", 6, 2],
		]
	)
	var physics := _physics()
	# Her açıda dikişler (x = 2, 4, 6) farklı fazda yakalanır.
	for degrees: float in [25.0, 30.0, 45.0, 60.0]:
		var tank := _tank(0.5, 1.7, deg_to_rad(degrees))
		var along := 1.5 * cos(deg_to_rad(degrees))
		for tick in 60:
			physics.move(tank, _frame(1), walls, DT)
		var slow := 0
		for tick in 600:
			physics.move(tank, _frame(1), walls, DT)
			if tank.x < 7.5 and (tank.x - tank.prev_x) / DT < along - 0.01:
				slow += 1
		assert_eq(slow, 0, "%d derece: kayarken hiçbir tick'te yavaşlama olmamalı" % degrees)
		assert_gt(tank.x, 4.2, "%d derece: dikişleri geçmeli" % degrees)


func test_nose_first_into_a_wall_stops_without_jitter() -> void:
	var walls := _box(Vector2i(6, 3))
	var physics := _physics()
	var tank := _tank(1.0, 1.5, PI)
	for tick in 240:
		physics.move(tank, _frame(1), walls, DT)
	var resting := tank.x
	for tick in 60:
		physics.move(tank, _frame(1), walls, DT)
		assert_almost_eq(tank.x, resting, 1e-9, "titreme yok")
	assert_almost_eq(
		resting, _thickness() / 2.0 + _config().get_float("tank.hull_length") / 2.0, 1e-9
	)
