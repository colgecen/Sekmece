extends PhysicsTestBase
## S-BUL-2, S-BUL-3, S-BUL-5, S-BUL-6: enerji, yansıma açısı, dar koridor, çift çarpma.


func _speed() -> float:
	return _config().get_float("bullet.speed")


func test_speed_is_preserved_over_ten_thousand_bounces() -> void:
	var walls := _map(Vector2i(12, 7), 5)
	var pool := _pool()
	var events := EventQueue.new()
	var rng := Pcg32.new(5)
	var start := _free_point(walls, rng, _radius() + 0.01)
	var speed := 60.0
	pool.spawn(start[0], start[1], speed * cos(0.7), speed * sin(0.7), 0)
	var bounces := 0
	var corner_ticks := 0
	var ticks := 0
	while bounces < 10000 and ticks < 200000:
		var before := absf(pool.vx[0])
		events.clear()
		pool.step(walls, DT, events)
		bounces += events.count
		ticks += 1
		# Düz yüz |vx|'i değiştirmez; değiştiyse köşeye çarpılmıştır.
		if absf(absf(pool.vx[0]) - before) > 1e-9:
			corner_ticks += 1
	assert_gte(bounces, 10000, "yeterli sekme olmalı (tick=%d)" % ticks)
	var now := sqrt(pool.vx[0] * pool.vx[0] + pool.vy[0] * pool.vy[0])
	gut.p(
		"sekme=%d köşe=%d göreli hız hatası=%s" % [bounces, corner_ticks, absf(now - speed) / speed]
	)
	assert_gt(corner_ticks, 50, "köşe yansımaları da sınanmalı")
	assert_lt(absf(now - speed) / speed, 1e-9)
	assert_eq(pool.diag, 0)


func test_reflection_angle_equals_incidence_on_all_four_faces() -> void:
	var walls := _box(Vector2i(6, 4))
	var half := _thickness() / 2.0
	var r := _radius()
	var events := EventQueue.new()
	var rng := Pcg32.new(33)
	# [başlangıç x, y, normal x, y]: her yüzün 0.5 hücre önünde, yüzün ortasında.
	var faces: Array = [
		[half + r + 0.5, 2.0, 1.0, 0.0],
		[6.0 - half - r - 0.5, 2.0, -1.0, 0.0],
		[3.0, half + r + 0.5, 0.0, 1.0],
		[3.0, 4.0 - half - r - 0.5, 0.0, -1.0],
	]
	var worst := 0.0
	for face: Array in faces:
		var nx: float = face[2]
		var ny: float = face[3]
		for i in 1000:
			var incidence := deg_to_rad(-60.0 + rng.next_float() * 120.0)
			# Yüze doğru yön: -n, `incidence` kadar döndürülmüş.
			var dx := -nx * cos(incidence) + ny * sin(incidence)
			var dy := -nx * sin(incidence) - ny * cos(incidence)
			var pool := _pool()
			pool.spawn(face[0], face[1], dx * _speed(), dy * _speed(), 0)
			for tick in 240:
				events.clear()
				pool.step(walls, DT, events)
				if events.count > 0:
					break
			assert_eq(events.count, 1, "yüz (%s, %s) i=%d" % [nx, ny, i])
			var ox := pool.vx[0]
			var oy := pool.vy[0]
			var angle_in := atan2(absf(dx * ny - dy * nx), -(dx * nx + dy * ny))
			var angle_out := atan2(absf(ox * ny - oy * nx), ox * nx + oy * ny)
			worst = maxf(worst, absf(angle_in - angle_out))
			# Teğet bileşen aynen korunur, normal bileşen işaret değiştirir.
			worst = maxf(worst, absf((ox * ny - oy * nx) - (dx * ny - dy * nx) * _speed()))
	gut.p("en büyük açı/teğet hatası: %s" % worst)
	assert_lt(worst, 1e-9)


func test_narrow_corridor_keeps_going_for_a_thousand_bounces() -> void:
	var walls := _box(Vector2i(40, 1))
	var pool := _pool()
	var events := EventQueue.new()
	var component := _speed() * sqrt(0.5)
	pool.spawn(0.5, 0.5, component, component, 0)
	var bounces := 0
	var ticks := 0
	var last_bounce_tick := 0
	var longest_gap := 0
	var min_x := INF
	var max_x := -INF
	while bounces < 1000 and ticks < 100000:
		events.clear()
		pool.step(walls, DT, events)
		ticks += 1
		if events.count > 0:
			bounces += events.count
			longest_gap = maxi(longest_gap, ticks - last_bounce_tick)
			last_bounce_tick = ticks
		min_x = minf(min_x, pool.x[0])
		max_x = maxf(max_x, pool.x[0])
		assert_false(_penetrates(walls, pool.x[0], pool.y[0], _radius()), "tick=%d" % ticks)
	assert_gte(bounces, 1000)
	assert_lt(longest_gap, 120, "bir saniyeden uzun sekmesiz kalmamalı")
	assert_lt(min_x, 1.0, "koridorun başına döner")
	assert_gt(max_x, 39.0, "koridorun sonuna ulaşır")
	assert_almost_eq(absf(pool.vy[0]), component, 1e-9)
	assert_eq(pool.diag, 0)


func test_never_bounces_twice_off_the_same_wall_in_one_tick() -> void:
	var rng := Pcg32.new(61)
	var events := EventQueue.new()
	var doubles: Array[String] = []
	var total := 0
	var diag := 0
	for map_seed in 20:
		var walls := _map(Vector2i(12, 7), map_seed)
		for i in 50:
			var pool := _pool()
			var start := _free_point(walls, rng, _radius() + 0.01)
			var angle := rng.next_float() * TAU
			var speed := 3.5 + rng.next_float() * 30.0
			pool.spawn(start[0], start[1], cos(angle) * speed, sin(angle) * speed, 0)
			for tick in 240:
				events.clear()
				pool.step(walls, DT, events)
				total += events.count
				for a in events.count:
					for b in range(a + 1, events.count):
						if events.a[a] == events.a[b]:
							doubles.append("map=%d i=%d tick=%d" % [map_seed, i, tick])
			diag += pool.diag
	assert_gt(total, 5000, "test yeterince sekme üretmeli")
	assert_eq(doubles, [], "%s" % [doubles.slice(0, 5)])
	assert_eq(diag, 0)
