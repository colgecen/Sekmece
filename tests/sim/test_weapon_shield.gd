extends WeaponTestBase
## S-HIT-2 ve S-WPN-shield (WEAPONS §2.6): kalkan yansıtır, tank ölmez, süre sonunda ölür.


func _duel(distance: float = 3.0) -> Simulation:
	var sim := _arena()
	sim.add_tank(5.0, 10.0, 0.0)
	sim.add_tank(5.0 + distance, 10.0, PI / 2.0)
	sim.give_weapon(1, Weapon.Kind.SHIELD)
	return sim


func _shoot(sim: Simulation, frames: Array[InputFrame]) -> void:
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)


func test_pickup_shields_at_once_and_fire_stays_normal() -> void:
	var sim := _duel()
	assert_eq(sim.tanks[1].shield_ticks, 480)
	assert_eq(sim.tanks[1].weapon, Weapon.Kind.NONE)
	var frames := _frames(sim)
	_pull(frames, 1)
	sim.step(frames)
	assert_eq(sim.bullets.owned_by(1), 1, "ateş tuşu normal mermi atar")
	assert_gt(sim.tanks[1].shield_ticks, 0)


func test_bullet_reflects_off_the_shield_without_a_kill() -> void:
	var sim := _duel()
	var frames := _frames(sim)
	_shoot(sim, frames)
	var turned_at := 0.0
	for tick in 120:
		sim.step(frames)
		if sim.bullets.vx[0] < 0.0:
			turned_at = sim.bullets.x[0]
			break
	assert_true(sim.tanks[1].alive)
	# Halka (0.30) + mermi (0.045) uzaklığında döner.
	assert_almost_eq(turned_at, 8.0 - 0.345, 0.03)


func test_tank_dies_after_the_shield_runs_out() -> void:
	var sim := _duel()
	var frames := _frames(sim)
	_run(sim, frames, 479)
	assert_gt(sim.tanks[1].shield_ticks, 0)
	_run(sim, frames, 1)
	assert_eq(sim.tanks[1].shield_ticks, 0, "tam 4 sn")
	_shoot(sim, frames)
	_run(sim, frames, 120)
	assert_false(sim.tanks[1].alive)


func test_laser_bomb_missiles_and_blasts_do_not_hurt_a_shield() -> void:
	for kind: int in [Weapon.Kind.LASER, Weapon.Kind.FRAG, Weapon.Kind.HOMING, Weapon.Kind.RC]:
		var sim := _duel()
		sim.give_weapon(0, kind)
		var frames := _frames(sim)
		_pull(frames, 0)
		_run(sim, frames, 1)
		_release(frames, 0)
		_run(sim, frames, 150)
		if kind == Weapon.Kind.RC or kind == Weapon.Kind.FRAG:
			_pull(frames, 0)
		_run(sim, frames, 200)
		assert_true(sim.tanks[1].alive, "silah %d" % kind)


func test_missile_bounces_off_the_shield() -> void:
	var sim := _duel()
	sim.give_weapon(0, Weapon.Kind.RC)
	var frames := _frames(sim)
	_shoot(sim, frames)
	var slot := sim.specials.first_of(0)
	_run(sim, frames, 130)
	assert_lt(sim.specials.vx[slot], 0.0)


func test_laser_reflects_off_the_shield() -> void:
	var sim := _duel()
	var points := sim.laser.trace(sim, 0)
	assert_almost_eq(points[2], 8.0 - 0.31, 1e-3, "halkada kırılır")
	assert_lt(points[4], points[2], "geri döner")


func test_point_blank_shot_into_a_shield_does_not_kill() -> void:
	var sim := _duel(0.5)
	var frames := _frames(sim)
	_shoot(sim, frames)
	assert_true(sim.tanks[1].alive)


func test_own_shield_reflects_own_returning_bullet() -> void:
	var sim := _arena(Vector2i(6, 3))
	sim.add_tank(3.0, 1.5, 0.0)
	sim.give_weapon(0, Weapon.Kind.SHIELD)
	var frames := _frames(sim)
	_shoot(sim, frames)
	_run(sim, frames, 470)
	assert_true(sim.tanks[0].alive)


func test_bullets_never_enter_walls_around_shielded_tanks() -> void:
	var rng := Pcg32.new(66)
	var inside := 0
	var reflections := 0
	for map_seed in 30:
		var walls := _map(Vector2i(6, 4), map_seed)
		var sim := Simulation.new(_config(), walls, map_seed)
		sim.pickups.kinds = PackedInt32Array()
		Spawner.place_tanks(sim, 4, _config())
		var frames := _frames(sim)
		for tick in 900:
			if tick % 40 == 0:
				for i in 4:
					frames[i].turn = rng.next_bounded(3) - 1
					frames[i].thrust = [1, 1, -1][rng.next_bounded(3)]
					if sim.tanks[i].shield_ticks == 0:
						sim.give_weapon(i, Weapon.Kind.SHIELD)
					_pull(frames, i)
			sim.step(frames)
			for frame in frames:
				frame.fire_pressed = false
			for e in sim.events.count:
				if sim.events.type[e] == EventQueue.Type.BOUNCE and sim.events.a[e] < 0:
					reflections += 1
			for i in sim.bullets.count:
				if _penetrates(walls, sim.bullets.x[i], sim.bullets.y[i], sim.bullets.radius_of(i)):
					inside += 1
		assert_eq(sim.alive_count(), 4, "kalkanlar sürekli yenileniyor")
		assert_eq(sim.bullets.diag, 0, "harita=%d" % map_seed)
	gut.p("kalkandan yansıma=%d" % reflections)
	assert_gt(reflections, 100)
	assert_eq(inside, 0)


func test_bomb_jammed_between_two_shields_keeps_moving_and_explodes_on_time() -> void:
	var sim := _arena()
	sim.add_tank(10.0, 10.0, 0.0)
	sim.add_tank(10.55, 10.0, PI)
	sim.give_weapon(0, Weapon.Kind.SHIELD)
	sim.give_weapon(1, Weapon.Kind.SHIELD)
	sim.give_weapon(0, Weapon.Kind.FRAG)
	var frames := _frames(sim)
	_shoot(sim, frames)
	var seen := {}
	for tick in 358:
		sim.step(frames)
		var slot := sim.specials.first_of(0)
		if slot >= 0:
			seen[snappedf(sim.specials.x[slot], 1e-4)] = true
	assert_gt(seen.size(), 1, "olduğu yerde donmaz")
	_run(sim, frames, 3)
	assert_eq(sim.specials.count_of(0), 0, "fitil 3 sn")
