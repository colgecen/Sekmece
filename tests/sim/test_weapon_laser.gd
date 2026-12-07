extends WeaponTestBase
## S-WPN-laser (WEAPONS §2.1): bas-tut nişan, bırak ateş; 4 parça, yoldaki herkes.


func _armed(sim: Simulation, index: int) -> void:
	sim.give_weapon(index, Weapon.Kind.LASER)


func test_holding_aims_and_releasing_fires_once() -> void:
	var sim := _arena()
	sim.add_tank(10.0, 10.0, 0.0)
	_armed(sim, 0)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	_hold(frames, 0)
	for tick in 60:
		sim.step(frames)
		assert_eq(_count_events(sim, EventQueue.Type.LASER), 0)
	assert_true(sim.tanks[0].charging, "nişan alıyor")
	_release(frames, 0)
	sim.step(frames)
	assert_eq(_count_events(sim, EventQueue.Type.LASER), 1)
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.NONE, "tek atış")
	assert_false(sim.tanks[0].charging)
	assert_eq(sim.bullets.count, 0, "mermi sınırına dahil değil")


func test_beam_has_four_parts_and_reflects_like_a_mirror() -> void:
	var sim := _arena(Vector2i(6, 6))
	sim.add_tank(3.0, 3.0, deg_to_rad(30.0))
	var laser := sim.laser
	var points := laser.trace(sim, 0)
	assert_eq(points.size(), 10, "4 parça = 5 nokta")
	# Her sekmede x ya da y bileşeni işaret değiştirir, diğeri aynı kalır.
	for i in range(1, 4):
		var before := (
			Vector2(points[i * 2] - points[i * 2 - 2], points[i * 2 + 1] - points[i * 2 - 1])
			. normalized()
		)
		var after := (
			Vector2(points[i * 2 + 2] - points[i * 2], points[i * 2 + 3] - points[i * 2 + 1])
			. normalized()
		)
		assert_almost_eq(absf(after.x), absf(before.x), 1e-4, "parça %d" % i)
		assert_almost_eq(absf(after.y), absf(before.y), 1e-4)
		assert_true((after.x * before.x < 0.0) != (after.y * before.y < 0.0))


func test_kills_everyone_on_the_path_including_after_a_bounce() -> void:
	# Doğuya ateş: ilk parçada B, duvardan dönünce yine yolda C (ve sahibi).
	var sim := _arena(Vector2i(8, 2))
	sim.add_tank(2.0, 0.5, 0.0)
	sim.add_tank(5.0, 0.5, 0.0)
	sim.add_tank(7.0, 0.5, 0.0)
	_armed(sim, 0)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)
	sim.step(frames)
	assert_false(sim.tanks[1].alive)
	assert_false(sim.tanks[2].alive)
	assert_false(sim.tanks[0].alive, "dönen ışın sahibini de vurur")
	assert_eq(_count_events(sim, EventQueue.Type.DEATH), 3, "her tank bir kez")


func test_owner_is_safe_on_the_first_part() -> void:
	var sim := _arena()
	sim.add_tank(10.0, 10.0, 0.7)
	_armed(sim, 0)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)
	sim.step(frames)
	assert_true(sim.tanks[0].alive)


func test_a_wall_shields_the_tank_behind_it() -> void:
	var sim := _arena(Vector2i(6, 3), [["v", 3, 1]])
	sim.add_tank(1.5, 1.5, 0.0)
	sim.add_tank(4.5, 1.5, 0.0)
	_armed(sim, 0)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)
	sim.step(frames)
	assert_true(sim.tanks[1].alive)
	assert_false(sim.tanks[0].alive, "ışın duvardan dönüp sahibini bulur")


func test_no_part_ever_crosses_a_wall() -> void:
	var rng := Pcg32.new(61)
	var failures := 0
	var shots := 0
	for map_seed in 50:
		var walls := _map(Vector2i(12, 7), map_seed)
		var sim := Simulation.new(_config(), walls, map_seed)
		var physics := _physics()
		for i in 10:
			sim.tanks.clear()
			sim.add_tank(
				rng.next_bounded(12) + 0.5, rng.next_bounded(7) + 0.5, rng.next_float() * TAU
			)
			for tick in rng.next_bounded(80):
				physics.move(sim.tanks[0], _frame(1), walls, DT)
			var points := sim.laser.trace(sim, 0)
			shots += 1
			# İlk nokta tank merkezidir; parçalar duvar içine giremez.
			for p in points.size() / 2 - 1:
				for w in walls.count:
					if _segment_enters(
						points[p * 2],
						points[p * 2 + 1],
						points[p * 2 + 2],
						points[p * 2 + 3],
						walls.min_x[w],
						walls.min_y[w],
						walls.max_x[w],
						walls.max_y[w]
					):
						failures += 1
	assert_eq(shots, 500)
	assert_eq(failures, 0)


func test_tap_shorter_than_a_frame_still_fires() -> void:
	var sim := _arena()
	sim.add_tank(10.0, 10.0, 0.0)
	_armed(sim, 0)
	var frames := _frames(sim)
	_pull(frames, 0)
	sim.step(frames)
	_release(frames, 0)
	sim.step(frames)
	assert_eq(_count_events(sim, EventQueue.Type.LASER), 1)


func test_beam_stays_visible_for_a_fifth_of_a_second() -> void:
	var sim := _arena()
	sim.add_tank(10.0, 10.0, 0.0)
	_armed(sim, 0)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)
	sim.step(frames)
	assert_eq(sim.laser.beam_ticks(0), 24)
	_run(sim, frames, 24)
	assert_eq(sim.laser.beam_ticks(0), 0)


func test_laser_games_are_deterministic() -> void:
	var hashes: Array[int] = []
	for run in 2:
		var sim := Simulation.new(_config(), _map(Vector2i(8, 5), 4), 4)
		Spawner.place_tanks(sim, 4, _config())
		var frames := _frames(sim)
		for tick in 400:
			if tick % 60 == 0:
				for i in 4:
					sim.give_weapon(i, Weapon.Kind.LASER)
					_pull(frames, i)
			elif tick % 60 == 20:
				for i in 4:
					_release(frames, i)
			frames[tick % 4].turn = 1
			sim.step(frames)
			for frame in frames:
				frame.fire_pressed = false
		hashes.append(sim.state_hash())
	assert_eq(hashes[0], hashes[1])


func test_a_cancelled_charge_does_not_fire() -> void:
	var sim := _arena()
	sim.add_tank(5.0, 10.0, 0.0)
	sim.give_weapon(0, Weapon.Kind.LASER)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 10)
	_release(frames, 0)
	frames[0].cancel = true
	sim.step(frames)
	assert_eq(_count_events(sim, EventQueue.Type.LASER), 0)
	assert_false(sim.tanks[0].charging)
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.LASER, "silah elde kalır")
