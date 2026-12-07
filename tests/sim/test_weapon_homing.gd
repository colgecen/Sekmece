extends WeaponTestBase
## S-WPN-homing (WEAPONS §2.4): labirent yoluyla en yakın rakip; 200 haritada hep ulaşır.


func _fire_homing(sim: Simulation, frames: Array[InputFrame]) -> void:
	sim.give_weapon(0, Weapon.Kind.HOMING)
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)


func _duel(map_seed: int, size: Vector2i) -> Simulation:
	var sim := Simulation.new(_config(), _map(size, map_seed), map_seed)
	sim.pickups.kinds = PackedInt32Array()
	Spawner.place_tanks(sim, 2, _config())
	return sim


func test_missile_flies_at_its_speed_and_spends_the_weapon() -> void:
	var sim := _arena()
	sim.add_tank(10.0, 10.0, 0.0)
	var frames := _frames(sim)
	_fire_homing(sim, frames)
	var slot := sim.specials.first_of(0)
	assert_gte(slot, 0)
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.NONE)
	_run(sim, frames, 30)
	var speed := sqrt(sim.specials.vx[slot] ** 2 + sim.specials.vy[slot] ** 2)
	assert_almost_eq(speed, 2.8, 1e-9)
	assert_almost_eq(sim.specials.vy[slot], 0.0, 1e-9, "rakip yoksa düz gider")


func test_turns_at_most_180_degrees_per_second() -> void:
	var sim := _arena()
	sim.add_tank(10.0, 10.0, 0.0)
	sim.add_tank(10.0, 15.0, 0.0)
	var frames := _frames(sim)
	_fire_homing(sim, frames)
	var slot := sim.specials.first_of(0)
	var before := atan2(sim.specials.vy[slot], sim.specials.vx[slot])
	_run(sim, frames, 60)
	var turned := angle_difference(before, atan2(sim.specials.vy[slot], sim.specials.vx[slot]))
	assert_between(turned, deg_to_rad(30.0), deg_to_rad(90.0) + 1e-6, "0.5 sn'de en çok 90")


func test_targets_the_nearest_opponent_by_path_not_by_air() -> void:
	# A'nın hemen sağında duvar arkasında B (kuş uçuşu 1, yolu uzun); solda uzakta C.
	var sim := _arena(Vector2i(8, 3), [["v", 5, 0], ["v", 5, 1]])
	sim.add_tank(4.5, 0.5, PI)
	sim.add_tank(5.5, 0.5, 0.0)
	sim.add_tank(1.5, 0.5, 0.0)
	var frames := _frames(sim)
	_fire_homing(sim, frames)
	assert_eq(sim.specials.target_of(sim.specials.first_of(0)), 2)


func test_reaches_the_opponent_on_two_hundred_maps() -> void:
	var sizes: Array[Vector2i] = [Vector2i(8, 5), Vector2i(12, 7), Vector2i(18, 10)]
	var failures: Array[String] = []
	var longest := 0
	for map_seed in 200:
		var sim := _duel(map_seed, sizes[map_seed % 3])
		# Yol bulmayı sınar: ömür sınırı kaldırılır, sahibi (zarar görmesin) dokunulmaz.
		sim.specials.missile_life = 100000
		sim.specials.owner_grace = 100000
		var frames := _frames(sim)
		_fire_homing(sim, frames)
		var ticks := 0
		while sim.tanks[1].alive and ticks < 120 * 60:
			sim.step(frames)
			ticks += 1
		longest = maxi(longest, ticks)
		if sim.tanks[1].alive:
			failures.append("harita=%d %s" % [map_seed, sizes[map_seed % 3]])
	gut.p("en uzun ulaşma: %.1f sn, ulaşamayan: %d" % [longest / 120.0, failures.size()])
	assert_eq(failures.size(), 0, "%s" % [failures.slice(0, 5)])


func test_never_enters_a_wall() -> void:
	var inside := 0
	for map_seed in 40:
		var sim := _duel(map_seed, Vector2i(8, 5))
		var frames := _frames(sim)
		_fire_homing(sim, frames)
		var slot := sim.specials.first_of(0)
		for tick in 700:
			sim.step(frames)
			if slot < 0 or sim.specials.active[slot] == 0:
				break
			if _penetrates(sim.walls, sim.specials.x[slot], sim.specials.y[slot], 0.05):
				inside += 1
	assert_eq(inside, 0)


func test_lasts_six_seconds() -> void:
	var sim := _arena(Vector2i(40, 22))
	sim.add_tank(2.0, 11.0, 0.0)
	var frames := _frames(sim)
	_fire_homing(sim, frames)
	_run(sim, frames, 718)
	assert_eq(sim.specials.count_of(0), 1)
	_run(sim, frames, 3)
	assert_eq(sim.specials.count_of(0), 0)


func test_can_hit_its_owner_after_half_a_second() -> void:
	var sim := _arena(Vector2i(3, 1))
	sim.add_tank(0.5, 0.5, 0.0)
	var frames := _frames(sim)
	_fire_homing(sim, frames)
	var death_tick := -1
	for tick in 600:
		sim.step(frames)
		if not sim.tanks[0].alive:
			death_tick = sim.tick
			break
	assert_gt(death_tick, 60, "ilk 0.5 sn sahibine dokunmaz")


func test_homing_is_deterministic() -> void:
	var hashes: Array[int] = []
	for run in 2:
		var sim := _duel(5, Vector2i(12, 7))
		var frames := _frames(sim)
		_fire_homing(sim, frames)
		frames[1].turn = 1
		frames[1].thrust = 1
		_run(sim, frames, 500)
		hashes.append(sim.state_hash())
	assert_eq(hashes[0], hashes[1])


func test_launching_and_steering_creates_no_objects() -> void:
	var sim := _duel(2, Vector2i(12, 7))
	var frames := _frames(sim)
	_fire_homing(sim, frames)
	_run(sim, frames, 30)
	var before := Performance.get_monitor(Performance.OBJECT_COUNT)
	_run(sim, frames, 200)
	assert_eq(Performance.get_monitor(Performance.OBJECT_COUNT), before)


func test_a_volley_on_the_largest_map_stays_cheap() -> void:
	var sim := Simulation.new(_config(), _map(Vector2i(40, 22), 4), 4)
	sim.pickups.kinds = PackedInt32Array()
	Spawner.place_tanks(sim, 8, _config())
	sim.specials.missile_life = 100000
	sim.specials.owner_grace = 100000
	var frames := _frames(sim)
	for i in 8:
		sim.give_weapon(i, Weapon.Kind.HOMING)
		sim.give_weapon(i, Weapon.Kind.SHIELD)
		sim.give_weapon(i, Weapon.Kind.HOMING)
		_pull(frames, i)
	_run(sim, frames, 1)
	for tank in sim.tanks:
		tank.shield_ticks = 100000
	var started := Time.get_ticks_usec()
	_run(sim, frames, 600)
	var average := (Time.get_ticks_usec() - started) / 600.0 / 1000.0
	gut.p("8 güdümlü füze, 40x22: tick ortalaması %.2f ms" % average)
	# Gevşek sınır: yavaş CI makinesi de geçsin; asıl ölçüm raporda.
	assert_lt(average, 4.0)
