extends TankTestBase
## S-FIRE-1, S-FIRE-2, S-FIRE-3 (duvar dibinde ateş) ve S-BUL-7 (mermi ömrü).


func _gun() -> Gun:
	return Gun.from_config(_config())


func _armed_pool() -> BulletPool:
	var lifetime := roundi(
		_config().get_float("bullet.lifetime") * _config().get_int("sim.tick_hz")
	)
	var pool := _pool(256, lifetime)
	pool.set_hit_rules(
		_config().get_float("tank.hull_length") / 2.0,
		_config().get_float("tank.hull_width") / 2.0,
		roundi(_config().get_float("bullet.self_hit_grace") * _config().get_int("sim.tick_hz"))
	)
	return pool


func _trigger(held: bool, pressed: bool) -> InputFrame:
	var input := InputFrame.new()
	input.fire = held
	input.fire_pressed = pressed
	return input


func test_at_most_five_bullets_per_tank() -> void:
	var walls := _box(Vector2i(20, 20))
	var gun := _gun()
	var pool := _armed_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(10.0, 10.0)]
	var fired := 0
	for attempt in 8:
		events.clear()
		gun.update(0, tanks, _trigger(true, true), walls, pool, events)
		fired += events.count
		# Aralık dolsun diye boş tick'ler.
		for tick in 40:
			gun.update(0, tanks, _trigger(false, false), walls, pool, events)
	assert_eq(pool.count, 5)
	assert_eq(pool.owned_by(0), 5)
	assert_eq(fired, 5, "reddedilen atış olay üretmez")


func test_limit_is_per_tank() -> void:
	var walls := _box(Vector2i(20, 20))
	var gun := _gun()
	var pool := _armed_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(5.0, 5.0), _tank(5.0, 15.0)]
	for attempt in 8:
		for index in 2:
			gun.update(index, tanks, _trigger(true, true), walls, pool, events)
		for tick in 40:
			for index in 2:
				gun.update(index, tanks, _trigger(false, false), walls, pool, events)
	assert_eq(pool.owned_by(0), 5)
	assert_eq(pool.owned_by(1), 5)


func test_interval_between_shots_is_a_quarter_second() -> void:
	var walls := _box(Vector2i(20, 20))
	var gun := _gun()
	var pool := _armed_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(10.0, 10.0)]
	var shot_ticks: Array[int] = []
	for tick in 100:
		events.clear()
		# Her tick yeniden basılıyor: yalnız aralık sınırlar.
		gun.update(0, tanks, _trigger(true, true), walls, pool, events)
		if events.count > 0:
			shot_ticks.append(tick)
	assert_eq(shot_ticks, [0, 30, 60, 90] as Array[int], "0.25 sn = 30 tick")


func test_holding_the_button_fires_once_without_auto_fire() -> void:
	var walls := _box(Vector2i(20, 20))
	var gun := _gun()
	assert_false(gun.auto_fire, "varsayılan balance.json'dan")
	var pool := _armed_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(10.0, 10.0)]
	gun.update(0, tanks, _trigger(true, true), walls, pool, events)
	for tick in 200:
		gun.update(0, tanks, _trigger(true, false), walls, pool, events)
	assert_eq(pool.count, 1)


func test_auto_fire_repeats_while_held() -> void:
	var walls := _box(Vector2i(20, 20))
	var gun := _gun()
	gun.auto_fire = true
	var pool := _armed_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(10.0, 10.0)]
	for tick in 61:
		gun.update(0, tanks, _trigger(true, false), walls, pool, events)
	assert_eq(pool.count, 3)


func test_dead_tank_cannot_fire() -> void:
	var walls := _box(Vector2i(20, 20))
	var pool := _armed_pool()
	var tanks: Array[TankState] = [_tank(10.0, 10.0)]
	tanks[0].alive = false
	_gun().update(0, tanks, _trigger(true, true), walls, pool, EventQueue.new())
	assert_eq(pool.count, 0)


func test_bullet_spawns_at_the_muzzle_along_the_turret() -> void:
	var walls := _box(Vector2i(20, 20))
	var pool := _armed_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(10.0, 10.0, 0.0)]
	tanks[0].turret_angle = PI / 2.0
	_gun().update(0, tanks, _trigger(true, true), walls, pool, events)
	assert_almost_eq(pool.x[0], 10.0, 1e-9)
	assert_almost_eq(pool.y[0], 10.0 + _config().get_float("bullet.muzzle_offset"), 1e-9)
	assert_almost_eq(pool.vx[0], 0.0, 1e-9)
	assert_almost_eq(pool.vy[0], _config().get_float("bullet.speed"), 1e-9)
	assert_eq(events.type[0], EventQueue.Type.FIRE)
	assert_eq(events.a[0], 0)


func test_point_blank_shot_kills_the_tank_in_front() -> void:
	var walls := _box(Vector2i(20, 20))
	var pool := _armed_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(10.0, 10.0, 0.0), _tank(10.4, 10.0, PI)]
	_gun().update(0, tanks, _trigger(true, true), walls, pool, events)
	assert_false(tanks[1].alive)
	assert_true(tanks[0].alive, "atan kendini vurmaz")
	assert_eq(pool.count, 0)
	assert_eq(events.count, 2, "atış + ölüm")
	assert_eq(tanks[0].cooldown, 30, "atış sayılır")


func test_firing_against_walls_never_puts_a_bullet_behind_them() -> void:
	var rng := Pcg32.new(303)
	var physics := _physics()
	var failures: Array[String] = []
	var reflected := 0
	var poses := 0
	var hl := _config().get_float("tank.hull_length") / 2.0
	for map_seed in 50:
		var walls := _map(Vector2i(12, 7), map_seed)
		for i in 25:
			var tank := _tank(
				rng.next_bounded(12) + 0.5, rng.next_bounded(7) + 0.5, rng.next_float() * TAU
			)
			# İleri ya da geri sürerek duvara yaslan.
			var drive := _frame(1 if rng.next_bounded(4) > 0 else -1)
			for tick in rng.next_bounded(160):
				physics.move(tank, drive, walls, DT)
			var tanks: Array[TankState] = [tank]
			var pool := _armed_pool()
			var events := EventQueue.new()
			_gun().update(0, tanks, _trigger(true, true), walls, pool, events)
			poses += 1
			var label := "map=%d i=%d" % [map_seed, i]
			if pool.count != 1:
				failures.append(label + " mermi yok")
				continue
			if pool.vx[0] * cos(tank.turret_angle) + pool.vy[0] * sin(tank.turret_angle) < 3.4:
				reflected += 1
			if _penetrates(walls, pool.x[0], pool.y[0], _radius()):
				failures.append(label + " mermi duvarın içinde")
			for w in walls.count:
				if _segment_enters(
					tank.x,
					tank.y,
					pool.x[0],
					pool.y[0],
					walls.min_x[w],
					walls.min_y[w],
					walls.max_x[w],
					walls.max_y[w]
				):
					failures.append(label + " mermi duvarın öbür yanında")
					break
	gut.p("poz=%d namluda sekme=%d (gövde yarı boyu %.2f)" % [poses, reflected, hl])
	assert_eq(poses, 1250)
	assert_gt(reflected, 150, "yeterince duvar dibi pozu sınanmalı")
	assert_eq(failures.size(), 0, "%s" % [failures.slice(0, 5)])


func test_bullet_disappears_after_ten_seconds_and_frees_the_slot() -> void:
	var walls := _box(Vector2i(20, 20))
	var gun := _gun()
	var pool := _armed_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(10.0, 10.0)]
	gun.update(0, tanks, _trigger(true, true), walls, pool, events)
	# Doğduğu tick dahil 1200 adım yaşar (tank listesi verilmiyor: kimse vurulmaz).
	for tick in 1200:
		pool.step(walls, DT, events)
	assert_eq(pool.count, 1, "10 sn dolmadan yok olmaz")
	pool.step(walls, DT, events)
	assert_eq(pool.count, 0)
	assert_eq(pool.owned_by(0), 0, "hak geri gelir")
