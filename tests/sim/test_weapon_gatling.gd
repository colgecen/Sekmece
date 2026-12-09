extends WeaponTestBase
## S-WPN-gatling (WEAPONS §2.3): basılı tutunca 12 mermi/sn, 24 mermi, sapma, yavaşlama.


func _armed() -> Simulation:
	var sim := _arena(Vector2i(40, 22))
	sim.add_tank(5.0, 11.0, 0.0)
	sim.give_weapon(0, Weapon.Kind.GATLING)
	return sim


func test_holding_fires_twelve_per_second_up_to_24() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	_pull(frames, 0)
	var shots: Array[int] = []
	for tick in 400:
		sim.step(frames)
		frames[0].fire_pressed = false
		if _count_events(sim, EventQueue.Type.FIRE) > 0:
			shots.append(tick)
	assert_eq(shots.size(), 24)
	for i in range(1, shots.size()):
		assert_eq(shots[i] - shots[i - 1], 10, "12/sn = 10 tick")
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.NONE, "mermi bitince silah biter")


func test_releasing_keeps_the_remaining_rounds() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 45)
	assert_eq(sim.tanks[0].ammo, 24 - 5)
	_release(frames, 0)
	_run(sim, frames, 600)
	assert_eq(sim.tanks[0].ammo, 19)
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.GATLING)


func test_pellets_are_fast_small_scattered_and_uncounted() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 235)
	assert_eq(sim.bullets.count, 24)
	assert_eq(sim.bullets.owned_by(0), 0)
	var widest := 0.0
	var spread := {}
	for i in 24:
		var angle := atan2(sim.bullets.vy[i], sim.bullets.vx[i])
		var speed := sqrt(sim.bullets.vx[i] ** 2 + sim.bullets.vy[i] ** 2)
		assert_almost_eq(speed, 4.0, 1e-9)
		assert_almost_eq(sim.bullets.radius_of(i), 0.03, 1e-12)
		widest = maxf(widest, absf(angle))
		spread[snappedf(angle, 1e-6)] = true
	assert_lte(widest, deg_to_rad(4.0) + 1e-9)
	assert_gt(widest, deg_to_rad(2.0), "sapma gerçekten rastgele")
	assert_gt(spread.size(), 20)


func test_pellets_live_three_seconds() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)
	_run(sim, frames, 359)
	assert_eq(sim.bullets.count, 1)
	_run(sim, frames, 2)
	assert_eq(sim.bullets.count, 0)


func test_tank_is_slower_only_while_firing() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	frames[0].thrust = -1
	var full := _config().get_float("tank.speed_backward")
	_run(sim, frames, 30)
	assert_almost_eq(sim.tanks[0].vx, -full, 1e-9, "silah elde ama ateş yok: tam hız")
	_pull(frames, 0)
	_run(sim, frames, 30)
	assert_almost_eq(sim.tanks[0].vx, -full * 0.6, 1e-9)
	_release(frames, 0)
	_run(sim, frames, 2)
	assert_almost_eq(sim.tanks[0].vx, -full, 1e-9)


func test_firing_into_a_wall_never_puts_pellets_behind_it() -> void:
	var sim := _arena(Vector2i(6, 3), [["v", 3, 1]])
	sim.add_tank(3.0 - 0.235, 1.5, 0.0)
	sim.add_tank(3.5, 1.5, 0.0)
	sim.give_weapon(0, Weapon.Kind.GATLING)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	assert_eq(sim.bullets.count, 1)
	assert_lt(sim.bullets.x[0], 3.0, "duvarın bu yanında")
	assert_lt(sim.bullets.vx[0], 0.0, "namluda sekti")
	assert_true(sim.tanks[1].alive)


func test_point_blank_pellet_kills_the_tank_in_front() -> void:
	var sim := _armed()
	sim.add_tank(5.42, 11.0, PI)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	assert_false(sim.tanks[1].alive)


func test_gatling_is_deterministic() -> void:
	var hashes: Array[int] = []
	for run in 2:
		var sim := _armed()
		var frames := _frames(sim)
		_pull(frames, 0)
		frames[0].turn = 1
		_run(sim, frames, 300)
		hashes.append(sim.state_hash())
	assert_eq(hashes[0], hashes[1])
