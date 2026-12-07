extends WeaponTestBase
## T-082: antrenmandaki ölümsüz tank. Mermiler içinden geçer, hiçbir silah öldürmez.


func _practice(size: Vector2i = Vector2i(8, 3)) -> Simulation:
	var sim := _arena(size)
	sim.add_tank(1.5, 1.5, 0.0)
	sim.tanks[0].immortal = true
	return sim


func test_own_bullet_passes_through() -> void:
	var sim := _practice(Vector2i(3, 3))
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	_release(frames, 0)
	_run(sim, frames, 600)
	assert_true(sim.tanks[0].alive)
	assert_eq(sim.bullets.count, 1, "mermi çarpmadan uçmayı sürdürür")


func test_no_weapon_kills_it() -> void:
	for kind: int in Weapon.available():
		var sim := _practice(Vector2i(3, 3))
		sim.give_weapon(0, kind)
		sim.tanks[0].shield_ticks = 0
		var frames := _frames(sim)
		_pull(frames, 0)
		_run(sim, frames, 30)
		_release(frames, 0)
		_run(sim, frames, 30)
		_pull(frames, 0)
		_run(sim, frames, 600)
		assert_true(sim.tanks[0].alive, "silah %d" % kind)


func test_point_blank_into_a_wall_is_harmless() -> void:
	var sim := _practice()
	sim.tanks[0].x = 7.7
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 120)
	assert_true(sim.tanks[0].alive)


func test_other_tanks_are_still_mortal_and_the_hash_knows_the_flag() -> void:
	var sim := _practice()
	sim.add_tank(5.5, 1.5, PI)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 200)
	assert_false(sim.tanks[1].alive)
	var plain := _arena()
	plain.add_tank(1.5, 1.5, 0.0)
	var flagged := _arena()
	flagged.add_tank(1.5, 1.5, 0.0)
	flagged.tanks[0].immortal = true
	assert_ne(plain.state_hash(), flagged.state_hash())
