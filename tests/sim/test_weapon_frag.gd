extends WeaponTestBase
## S-WPN-frag (WEAPONS §2.2): yavaş bomba; tekrar basınca, duvarda ya da 3 sn'de 16 parça.


func _armed(x: float, y: float, angle: float, size: Vector2i = Vector2i(20, 20)) -> Simulation:
	var sim := _arena(size)
	sim.add_tank(x, y, angle)
	sim.give_weapon(0, Weapon.Kind.FRAG)
	return sim


func _launch(sim: Simulation, frames: Array[InputFrame]) -> void:
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)


func test_bomb_is_slower_than_a_bullet_and_one_per_weapon() -> void:
	var sim := _armed(10.0, 10.0, 0.0)
	var frames := _frames(sim)
	_launch(sim, frames)
	assert_eq(sim.specials.count_of(0), 1)
	assert_eq(sim.bullets.count, 0)
	var slot := sim.specials.first_of(0)
	assert_almost_eq(sim.specials.vx[slot], 3.5 * 0.8, 1e-9)
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.FRAG, "patlatana kadar elde")


func test_second_press_detonates_into_sixteen_shards() -> void:
	var sim := _armed(10.0, 10.0, 0.0)
	var frames := _frames(sim)
	_launch(sim, frames)
	_run(sim, frames, 60)
	_pull(frames, 0)
	sim.step(frames)
	assert_eq(_count_events(sim, EventQueue.Type.EXPLOSION), 1)
	assert_eq(sim.specials.count_of(0), 0)
	assert_eq(sim.bullets.count, 16)
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.NONE)
	assert_eq(sim.bullets.owned_by(0), 0, "5 mermi sınırına sayılmaz")
	var angles: Array[float] = []
	for i in 16:
		var speed := sqrt(sim.bullets.vx[i] ** 2 + sim.bullets.vy[i] ** 2)
		assert_almost_eq(speed, 4.0, 1e-9)
		assert_almost_eq(sim.bullets.radius_of(i), 0.03, 1e-12)
		angles.append(fposmod(atan2(sim.bullets.vy[i], sim.bullets.vx[i]), TAU))
	angles.sort()
	for i in 16:
		var gap := fposmod(angles[(i + 1) % 16] - angles[i], TAU)
		assert_between(gap, TAU / 16.0 - deg_to_rad(8.5), TAU / 16.0 + deg_to_rad(8.5))


func test_first_wall_hit_detonates() -> void:
	var sim := _armed(2.0, 2.0, 0.0, Vector2i(4, 4))
	var frames := _frames(sim)
	_launch(sim, frames)
	var ticks := 0
	while sim.specials.count_of(0) > 0 and ticks < 600:
		sim.step(frames)
		ticks += 1
	# Namludan (2.3) duvar yüzü - yarıçap (3.905) mesafesi, 2.8 c/sn.
	assert_almost_eq(ticks / 120.0, (3.905 - 2.3) / 2.8, 0.03)
	assert_eq(sim.bullets.count, 16)


func test_fuse_is_three_seconds() -> void:
	var sim := _armed(1.0, 10.0, 0.0, Vector2i(40, 20))
	var frames := _frames(sim)
	_launch(sim, frames)
	_run(sim, frames, 358)
	assert_eq(sim.specials.count_of(0), 1)
	_run(sim, frames, 2)
	assert_eq(sim.specials.count_of(0), 0)


func test_bomb_kills_the_tank_it_hits_and_still_explodes() -> void:
	var sim := _armed(5.0, 10.0, 0.0)
	sim.add_tank(7.0, 10.0, 0.0)
	var frames := _frames(sim)
	_launch(sim, frames)
	for tick in 120:
		sim.step(frames)
		if not sim.tanks[1].alive:
			break
	assert_false(sim.tanks[1].alive)
	assert_true(sim.tanks[0].alive, "bomba sahibini değil hedefi vurur")
	assert_eq(sim.specials.count_of(0), 0)
	assert_eq(sim.bullets.count, 16, "yine patlar")


func test_shards_bounce_expire_and_can_kill_the_owner() -> void:
	var sim := _armed(2.0, 2.0, 0.0, Vector2i(4, 4))
	var frames := _frames(sim)
	_launch(sim, frames)
	var bounces := 0
	for tick in 360:
		sim.step(frames)
		bounces += _count_events(sim, EventQueue.Type.BOUNCE)
		if not sim.tanks[0].alive:
			break
	assert_false(sim.tanks[0].alive, "küçük odada parçalar sahibini bulur")
	assert_gt(bounces, 0)
	_run(sim, frames, 400)
	assert_eq(sim.bullets.count, 0, "2.5 sn sonra biterler")


func test_point_blank_wall_explodes_at_the_muzzle() -> void:
	var sim := _armed(3.7, 2.0, 0.0, Vector2i(4, 4))
	var frames := _frames(sim)
	_pull(frames, 0)
	sim.step(frames)
	assert_eq(_count_events(sim, EventQueue.Type.EXPLOSION), 1)
	assert_eq(sim.specials.count_of(0), 0)


func test_new_weapon_while_the_bomb_flies_is_kept() -> void:
	var sim := _armed(10.0, 10.0, 0.0)
	var frames := _frames(sim)
	_launch(sim, frames)
	sim.give_weapon(0, Weapon.Kind.FRAG)
	_run(sim, frames, 400)
	assert_eq(sim.specials.count_of(0), 0, "eski bomba kendi süresinde patlar")
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.FRAG, "yeni silah harcanmaz")


func test_at_most_two_special_objects_per_tank() -> void:
	var sim := _armed(10.0, 10.0, 0.0)
	var frames := _frames(sim)
	for i in 3:
		sim.give_weapon(0, Weapon.Kind.FRAG)
		_launch(sim, frames)
		_run(sim, frames, 40)
	assert_eq(sim.specials.count_of(0), 2)
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.FRAG, "atılamayan silah elde kalır")


func test_bombs_and_shards_never_enter_walls_and_stay_deterministic() -> void:
	var hashes: Array[int] = []
	var inside := 0
	for run in 2:
		var rng := Pcg32.new(7)
		var last := 0
		for map_seed in 20:
			var walls := _map(Vector2i(8, 5), map_seed)
			var sim := Simulation.new(_config(), walls, map_seed)
			sim.pickups.kinds = PackedInt32Array()
			Spawner.place_tanks(sim, 4, _config())
			var frames := _frames(sim)
			for tick in 480:
				if tick % 90 == 0:
					for i in 4:
						sim.give_weapon(i, Weapon.Kind.FRAG)
						frames[i].turn = rng.next_bounded(3) - 1
						_pull(frames, i)
				sim.step(frames)
				for frame in frames:
					frame.fire_pressed = false
				for i in sim.bullets.count:
					if _penetrates(
						walls, sim.bullets.x[i], sim.bullets.y[i], sim.bullets.radius_of(i)
					):
						inside += 1
			last = last ^ sim.state_hash()
		hashes.append(last)
	assert_eq(inside, 0)
	assert_eq(hashes[0], hashes[1])


func test_state_hash_sees_the_difference_between_a_bullet_and_a_shard() -> void:
	var a := _arena()
	var b := _arena()
	a.bullets.spawn(5.0, 5.0, 1.0, 0.0, 0)
	b.bullets.spawn_fragment(5.0, 5.0, 1.0, 0.0, 0, 0.03, 300)
	assert_ne(a.state_hash(), b.state_hash())
