extends WeaponTestBase
## S-WPN-rc (WEAPONS §2.5): tank donar, füze yönlendirilir, tekrar basınca küçük patlama.


func _armed(size: Vector2i = Vector2i(40, 22), x: float = 5.0, y: float = 11.0) -> Simulation:
	var sim := _arena(size)
	sim.add_tank(x, y, 0.0)
	sim.give_weapon(0, Weapon.Kind.RC)
	return sim


func _launch(sim: Simulation, frames: Array[InputFrame]) -> int:
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)
	return sim.specials.first_of(0)


func test_tank_freezes_while_the_missile_flies() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	_launch(sim, frames)
	var tank := sim.tanks[0]
	frames[0].thrust = 1
	frames[0].turn = 1
	frames[0].aim_angle = 2.0
	_run(sim, frames, 60)
	assert_eq([tank.x, tank.y, tank.angle, tank.turret_angle], [5.0, 11.0, 0.0, 0.0])


func test_classic_left_right_steers_at_220_degrees_per_second() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	var slot := _launch(sim, frames)
	var speed := sqrt(sim.specials.vx[slot] ** 2 + sim.specials.vy[slot] ** 2)
	assert_almost_eq(speed, 2.5, 1e-9)
	frames[0].turn = 1
	_run(sim, frames, 30)
	var heading := atan2(sim.specials.vy[slot], sim.specials.vx[slot])
	assert_almost_eq(heading, deg_to_rad(55.0), 1e-6, "0.25 sn x 220")


func test_direction_keys_turn_toward_that_heading() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	var slot := _launch(sim, frames)
	frames[0].move_y = -1
	_run(sim, frames, 120)
	var heading := atan2(sim.specials.vy[slot], sim.specials.vx[slot])
	assert_almost_eq(heading, -PI / 2.0, 1e-6, "kuzeye döner ve orada kalır")


func test_second_press_blasts_a_small_area_and_frees_the_tank() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	var slot := _launch(sim, frames)
	# Patlama anında füzeye göre: biri içeride, biri dışarıda.
	_run(sim, frames, 59)
	var x := sim.specials.x[slot] + 2.5 * DT
	sim.add_tank(x, 11.0 + 0.14 + 0.14, 0.0)
	sim.add_tank(x, 11.0 - 0.14 - 0.17, 0.0)
	frames = _frames(sim)
	_pull(frames, 0)
	sim.step(frames)
	assert_eq(_count_events(sim, EventQueue.Type.EXPLOSION), 1)
	assert_false(sim.tanks[1].alive, "gövdesi 0.15 içinde")
	assert_true(sim.tanks[2].alive, "0.17 uzakta")
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.NONE)
	assert_eq(sim.bullets.count, 0, "patlatma normal mermi atmaz")
	_release(frames, 0)
	frames[0].thrust = 1
	_run(sim, frames, 30)
	assert_gt(sim.tanks[0].x, 5.0, "tank yeniden hareket eder")


func test_missile_lasts_eight_seconds_and_bounces() -> void:
	var sim := _armed(Vector2i(8, 5), 2.0, 2.0)
	var frames := _frames(sim)
	_launch(sim, frames)
	var inside := 0
	var slot := sim.specials.first_of(0)
	sim.tanks[0].alive = false  # kendi füzesine kurban gitmesin
	for tick in 958:
		sim.step(frames)
		if _penetrates(sim.walls, sim.specials.x[slot], sim.specials.y[slot], 0.05):
			inside += 1
	assert_eq(sim.specials.count_of(0), 1)
	assert_eq(inside, 0)
	_run(sim, frames, 3)
	assert_eq(sim.specials.count_of(0), 0)


func test_dead_pilot_loses_control() -> void:
	var sim := _armed()
	var frames := _frames(sim)
	var slot := _launch(sim, frames)
	sim.tanks[0].alive = false
	frames[0].turn = 1
	_run(sim, frames, 60)
	assert_almost_eq(sim.specials.vy[slot], 0.0, 1e-9, "düz uçmaya devam")


func test_the_missile_kills_a_tank_it_touches_even_its_pilot() -> void:
	var sim := _armed(Vector2i(3, 1), 0.5, 0.5)
	var frames := _frames(sim)
	_launch(sim, frames)
	for tick in 600:
		sim.step(frames)
		if not sim.tanks[0].alive:
			break
	assert_false(sim.tanks[0].alive, "duvardan dönen füze donuk pilotu bulur")
	assert_gt(sim.tick, 60, "ilk 0.5 sn dokunmaz")


func test_rc_is_deterministic() -> void:
	var hashes: Array[int] = []
	for run in 2:
		var sim := _armed(Vector2i(8, 5), 2.0, 2.0)
		var frames := _frames(sim)
		_launch(sim, frames)
		frames[0].turn = -1
		_run(sim, frames, 300)
		hashes.append(sim.state_hash())
	assert_eq(hashes[0], hashes[1])


func test_blast_does_not_reach_through_a_wall() -> void:
	var sim := _arena(Vector2i(8, 3), [["v", 4, 1]])
	sim.add_tank(2.0, 1.5, 0.0)
	sim.add_tank(4.0 + 0.04 + 0.19, 1.5, 0.0)
	sim.give_weapon(0, Weapon.Kind.RC)
	var frames := _frames(sim)
	var slot := _launch(sim, frames)
	sim.specials.x[slot] = 4.0 - 0.035 - 0.05 - 0.001
	sim.specials.vx[slot] = 0.0
	sim.specials.detonate(sim, slot)
	assert_true(sim.tanks[1].alive)
