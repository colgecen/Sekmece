extends TankTestBase
## T-071: botların mermi izleyicisi çekirdek çözücüyle aynı sonucu verir (BOTS §4).

const SIZES: Array[Vector2i] = [Vector2i(6, 4), Vector2i(12, 7), Vector2i(18, 10)]


func _follow(tracer: BulletTracer, seconds: float) -> void:
	var left := seconds
	var guard := 0
	while left > 1e-12 and guard < 5000:
		left -= tracer.leg(left)
		guard += 1


## [duvarlar, x, y, vx, vy]
func _random_shot(rng: Pcg32, shot: int) -> Array:
	var size := SIZES[shot % SIZES.size()]
	var x := rng.next_bounded(size.x) + 0.2 + rng.next_float() * 0.6
	var y := rng.next_bounded(size.y) + 0.2 + rng.next_float() * 0.6
	var angle := rng.next_float() * TAU
	var speed := 2.0 + rng.next_float() * 4.0
	return [_map(size, shot % 50), x, y, cos(angle) * speed, sin(angle) * speed]


func test_thousand_random_shots_are_identical_to_the_core() -> void:
	var rng := Pcg32.new(71)
	var dt := 1.0 / 120.0
	var bounces_total := 0
	var mismatches: Array[String] = []
	for shot in 1000:
		var data := _random_shot(rng, shot)
		var walls: MazeWalls = data[0]
		var tracer := BulletTracer.new(_config(), walls)
		var pool := BulletPool.new(1, tracer.radius, 100000)
		var events := EventQueue.new()
		var ticks := 1 + rng.next_bounded(1200)
		pool.spawn(data[1], data[2], data[3], data[4], 0)
		var bounces := 0
		for tick in ticks:
			events.clear()
			pool.step(walls, dt, events)
			bounces += events.count
		tracer.start(data[1], data[2], data[3], data[4])
		tracer.advance_ticks(ticks, dt)
		bounces_total += bounces
		if tracer.bounces != bounces or tracer.x != pool.x[0] or tracer.y != pool.y[0]:
			mismatches.append("atış=%d sekme=%d/%d" % [shot, tracer.bounces, bounces])
	assert_eq(mismatches, [], "%s" % [mismatches.slice(0, 5)])
	assert_gt(bounces_total, 3000)


## Botların kullandığı hızlı yol, baktıkları sekme derinliğinde çekirdekle örtüşür.
func test_fast_legs_match_the_first_four_bounces() -> void:
	var rng := Pcg32.new(73)
	var dt := 1.0 / 120.0
	var worst := 0.0
	var compared := 0
	var mismatches: Array[String] = []
	for shot in 1000:
		var data := _random_shot(rng, shot)
		var walls: MazeWalls = data[0]
		var tracer := BulletTracer.new(_config(), walls)
		var pool := BulletPool.new(1, tracer.radius, 100000)
		var events := EventQueue.new()
		pool.spawn(data[1], data[2], data[3], data[4], 0)
		var points: Array[Vector2] = []
		for tick in 1200:
			events.clear()
			pool.step(walls, dt, events)
			for e in events.count:
				points.append(Vector2(events.x[e], events.y[e]))
			if points.size() >= 4:
				break
		tracer.start(data[1], data[2], data[3], data[4])
		var found := 0
		var guard := 0
		while found < mini(points.size(), 4) and guard < 500:
			guard += 1
			tracer.leg(10.0)
			if tracer.bounced:
				var error := Vector2(tracer.x, tracer.y).distance_to(points[found])
				worst = maxf(worst, error)
				if error > 1e-5:
					mismatches.append("atış=%d sekme=%d" % [shot, found])
				found += 1
				compared += 1
		if found < mini(points.size(), 4):
			mismatches.append("atış=%d eksik sekme" % shot)
	gut.p("karşılaştırılan sekme=%d, en büyük fark=%s" % [compared, worst])
	assert_eq(mismatches, [], "%s" % [mismatches.slice(0, 5)])


func test_muzzle_trace_matches_a_real_shot_even_against_a_wall() -> void:
	var rng := Pcg32.new(72)
	var mismatches: Array[String] = []
	var against_wall := 0
	for shot in 600:
		var walls := _map(Vector2i(8, 5), shot % 40)
		var sim := Simulation.new(_config(), walls, shot)
		sim.pickups.kinds = PackedInt32Array()
		Spawner.place_tanks(sim, 1, _config())
		var tank := sim.tanks[0]
		var idle: Array[InputFrame] = [InputFrame.new()]
		# Rastgele sür: bir kısmında namlu duvara dayalı kalır.
		idle[0].thrust = 1
		idle[0].turn = rng.next_bounded(3) - 1
		for tick in 40 + rng.next_bounded(200):
			sim.step(idle)
		idle[0].thrust = 0
		idle[0].turn = 0
		var tracer := BulletTracer.new(_config(), walls)
		tracer.from_muzzle(tank.x, tank.y, tank.turret_angle)
		against_wall += tracer.bounces
		idle[0].fire_pressed = true
		sim.step(idle)
		idle[0].fire_pressed = false
		sim.tanks[0].alive = false
		var ticks := 10 + rng.next_bounded(100)
		for tick in ticks - 1:
			sim.step(idle)
		_follow(tracer, ticks / 120.0)
		if sim.bullets.count == 1:
			var error := Vector2(tracer.x - sim.bullets.x[0], tracer.y - sim.bullets.y[0]).length()
			if error > 1e-6:
				mismatches.append("atış=%d hata=%f" % [shot, error])
	assert_eq(mismatches, [], "%s" % [mismatches.slice(0, 5)])
	assert_gt(against_wall, 10, "duvar dibi durumları da sınandı")


func test_leg_stops_at_the_time_limit_and_reports_the_bounce() -> void:
	var tracer := BulletTracer.new(_config(), _box(Vector2i(3, 3)))
	tracer.start(1.5, 1.5, 3.0, 0.0)
	var used := tracer.leg(0.05)
	assert_almost_eq(used, 0.05, 1e-12)
	assert_almost_eq(tracer.x, 1.65, 1e-9)
	assert_false(tracer.bounced)
	while not tracer.bounced:
		tracer.leg(10.0)
	assert_almost_eq(tracer.x, 3.0 - 0.035 - 0.045, 1e-5)
	assert_lt(tracer.vx, 0.0)
