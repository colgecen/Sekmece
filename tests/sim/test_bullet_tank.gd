extends TankTestBase
## S-HIT-1 (hareketli tank, yüksek hız: kaçırma yok) ve S-FIRE-4 (kendini vurma gecikmesi).


func _hl() -> float:
	return _config().get_float("tank.hull_length") / 2.0


func _hw() -> float:
	return _config().get_float("tank.hull_width") / 2.0


func _grace_ticks() -> int:
	return roundi(_config().get_float("bullet.self_hit_grace") * _config().get_int("sim.tick_hz"))


func _hit_pool() -> BulletPool:
	var pool := _pool()
	pool.set_hit_rules(_hl(), _hw(), _grace_ticks())
	return pool


## Tankı (fizik çözücüsü olmadan) sabit hızla öteler ve mermileri bir tick ilerletir.
func _step_moving(
	pool: BulletPool, walls: MazeWalls, tanks: Array[TankState], events: EventQueue
) -> void:
	for tank in tanks:
		tank.save_pose()
		tank.x += tank.vx * DT
		tank.y += tank.vy * DT
	events.clear()
	pool.step(walls, DT, events, tanks)


## Mermi sahibi 0, hedef 1 olan tek atışta hedefin öldüğü tick (0 tabanlı); ıskada -1.
func _death_tick(
	walls: MazeWalls, bx: float, by: float, bvx: float, bvy: float, target: TankState, ticks: int
) -> int:
	var pool := _hit_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(1.0, 1.0), target]
	pool.spawn(bx, by, bvx, bvy, 0)
	for tick in ticks:
		_step_moving(pool, walls, tanks, events)
		if not target.alive:
			return tick
	return -1


func test_closed_form_hit_tick_for_a_resting_tank() -> void:
	var walls := _box(Vector2i(20, 20))
	for speed: float in [3.5, 10.5, 60.0, 400.0]:
		var target := _tank(15.0, 10.0, 0.0)
		var travel := 15.0 - _hl() - _radius() - 5.0
		var expected := floori(travel / speed / DT)
		var got := _death_tick(walls, 5.0, 10.0, speed, 0.0, target, expected + 5)
		assert_eq(got, expected, "hız %s" % speed)


func test_closed_form_hit_tick_for_an_approaching_tank() -> void:
	# Tank mermiye doğru 1.5 hücre/sn geliyor: kapanma hızı toplanır.
	var walls := _box(Vector2i(20, 20))
	for speed: float in [3.5, 10.5, 60.0]:
		var target := _tank(15.0, 10.0, 0.0)
		target.vx = -1.5
		var travel := 15.0 - _hl() - _radius() - 5.0
		var expected := floori(travel / (speed + 1.5) / DT)
		assert_eq(_death_tick(walls, 5.0, 10.0, speed, 0.0, target, expected + 5), expected)


func test_sideways_tank_exposes_its_length() -> void:
	# 90 derece dönük tankın x yönünde yarı genişliği hw'dir.
	var walls := _box(Vector2i(20, 20))
	var target := _tank(15.0, 10.0, PI / 2.0)
	var expected := floori((15.0 - _hw() - _radius() - 5.0) / 10.0 / DT)
	assert_eq(_death_tick(walls, 5.0, 10.0, 10.0, 0.0, target, expected + 5), expected)


func _distance_to_hull(tank_x: float, tank_y: float, angle: float, x: float, y: float) -> float:
	var rx := x - tank_x
	var ry := y - tank_y
	var lx := absf(rx * cos(angle) + ry * sin(angle)) - _hl()
	var ly := absf(ry * cos(angle) - rx * sin(angle)) - _hw()
	return sqrt(maxf(lx, 0.0) ** 2 + maxf(ly, 0.0) ** 2)


func test_moving_targets_agree_with_dense_sampling() -> void:
	var walls := _box(Vector2i(20, 20))
	var rng := Pcg32.new(909)
	var substeps := 400
	var hits := 0
	var checked := 0
	var failures: Array[String] = []
	for i in 600:
		var angle := rng.next_float() * TAU
		var tx := 10.0 + rng.next_float()
		var ty := 10.0 + rng.next_float()
		var tvx := (rng.next_float() - 0.5) * 3.0
		var tvy := (rng.next_float() - 0.5) * 3.0
		var speed := 3.5 + rng.next_float() * 56.0
		var from := rng.next_float() * TAU
		var bx := tx + cos(from) * 2.0
		var by := ty + sin(from) * 2.0
		# Hedefe doğru, biraz saçılmayla: yarısı vurur, yarısı sıyırır.
		var aim := atan2(ty - by, tx - bx) + (rng.next_float() - 0.5) * 0.4
		var bvx := cos(aim) * speed
		var bvy := sin(aim) * speed
		var ticks := ceili(3.0 / speed / DT)
		var oracle := -1
		var closest := INF
		for s in ticks * substeps:
			var time := (s + 1) * DT / substeps
			var d := _distance_to_hull(
				tx + tvx * time, ty + tvy * time, angle, bx + bvx * time, by + bvy * time
			)
			closest = minf(closest, d)
			if d < _radius():
				@warning_ignore("integer_division")
				oracle = s / substeps
				break
		# Örnekleme aralığından ince sıyırmalar kararsızdır, atlanır.
		if oracle < 0 and closest < _radius() + (speed + 3.0) * DT / substeps:
			continue
		checked += 1
		var target := _tank(tx, ty, angle)
		target.vx = tvx
		target.vy = tvy
		var got := _death_tick(walls, bx, by, bvx, bvy, target, ticks)
		if oracle >= 0:
			hits += 1
			# Tick sınırına denk gelen temas bir önceki tick'e düşebilir.
			if got != oracle and got != oracle - 1:
				failures.append("i=%d hız=%.1f beklenen=%d gelen=%d" % [i, speed, oracle, got])
		elif got != -1:
			failures.append("i=%d sahte isabet tick=%d en_yakın=%f" % [i, got, closest])
	gut.p("denenen=%d isabet=%d" % [checked, hits])
	assert_gt(hits, 100)
	assert_gt(checked - hits, 100, "ıskalar da sınanmalı")
	assert_eq(failures.size(), 0, "%s" % [failures.slice(0, 5)])


func test_owner_is_safe_during_the_grace_period_only() -> void:
	var walls := _box(Vector2i(8, 8))
	var pool := _hit_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(4.0, 4.0)]
	pool.spawn(4.0, 4.0, 0.0, 0.0, 0)
	assert_eq(_grace_ticks(), 12, "0.1 sn = 12 tick")
	for tick in 12:
		pool.step(walls, DT, events, tanks)
		assert_true(tanks[0].alive, "tick=%d gecikme içinde" % tick)
	events.clear()
	pool.step(walls, DT, events, tanks)
	assert_false(tanks[0].alive, "gecikme bitince sahibi de vurulur")
	assert_eq(pool.count, 0, "mermi harcanır")
	assert_eq(events.count, 1)
	assert_eq(events.type[0], EventQueue.Type.DEATH)
	assert_eq(events.a[0], 0, "ölen")
	assert_eq(events.b[0], 0, "mermi sahibi")


func test_other_tanks_have_no_grace() -> void:
	var walls := _box(Vector2i(8, 8))
	var pool := _hit_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(1.0, 1.0), _tank(4.0, 4.0)]
	pool.spawn(4.0, 4.0, 0.0, 0.0, 0)
	pool.step(walls, DT, events, tanks)
	assert_false(tanks[1].alive)


func test_a_dead_tank_does_not_stop_further_bullets() -> void:
	var walls := _box(Vector2i(8, 8))
	var pool := _hit_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(1.0, 1.0), _tank(4.0, 4.0)]
	pool.spawn(4.0, 4.0, 0.0, 0.0, 0)
	pool.spawn(4.0, 4.0, 0.0, 0.0, 0)
	pool.step(walls, DT, events, tanks)
	assert_eq(events.count, 1, "tek ölüm")
	assert_eq(pool.count, 1, "ikinci mermi yoluna devam eder")


func test_earliest_tank_along_the_path_dies() -> void:
	var walls := _box(Vector2i(20, 20))
	var pool := _hit_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(1.0, 1.0), _tank(10.4, 10.0), _tank(10.0, 10.0)]
	# Tek tick'te ikisini de süpürecek kadar hızlı: önce x=10.0'daki vurulur.
	pool.spawn(9.0, 10.0, 600.0, 0.0, 0)
	pool.step(walls, DT, events, tanks)
	assert_false(tanks[2].alive, "yakın olan ölür")
	assert_true(tanks[1].alive)


func test_wall_between_bullet_and_tank_protects_it() -> void:
	# x=3 duvarının hemen arkasına yaslanmış tank: mermi duvardan seker.
	var walls := _box(Vector2i(6, 3), [["v", 3, 1]])
	var pool := _hit_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [
		_tank(0.5, 0.5), _tank(3.0 + _thickness() / 2.0 + _hl(), 1.5, 0.0)
	]
	pool.spawn(2.0, 1.5, 60.0, 0.0, 0)
	for tick in 3:
		pool.step(walls, DT, events, tanks)
	assert_true(tanks[1].alive)
	assert_lt(pool.vx[0], 0.0, "duvardan geri döndü")


func test_bounced_bullet_can_hit_after_the_wall() -> void:
	var walls := _box(Vector2i(6, 3))
	var pool := _hit_pool()
	var events := EventQueue.new()
	var tanks: Array[TankState] = [_tank(3.0, 1.5)]
	# Duvara doğru giden mermi seker ve gecikme bittikten sonra sahibine döner.
	pool.spawn(3.5, 1.5, 6.0, 0.0, 0)
	for tick in 240:
		pool.step(walls, DT, events, tanks)
		if not tanks[0].alive:
			break
	assert_false(tanks[0].alive)
