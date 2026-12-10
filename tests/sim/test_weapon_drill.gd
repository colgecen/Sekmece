extends WeaponTestBase
## S-WPN-drill (WEAPONS §2.7): çubuk duvardan geçer, dönerken süpürür, en çok bir rakip öldürür.

## Tank 0 (5,10)'da +x'e bakar; x=6'da önünde duvar vardır.
const WALL: Array = [["v", 6, 9], ["v", 6, 10]]


func _game(enemy: Vector2, walls: Array = WALL) -> Simulation:
	var sim := _arena(Vector2i(20, 20), walls)
	sim.add_tank(5.5, 10.0, 0.0)
	sim.add_tank(enemy.x, enemy.y, PI / 2.0)
	sim.give_weapon(0, Weapon.Kind.DRILL)
	return sim


func test_pickup_starts_the_drill_and_fire_stays_normal() -> void:
	var sim := _game(Vector2(15.0, 15.0))
	assert_eq(sim.tanks[0].drill_ticks, 720)
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.NONE)
	var frames := _frames(sim)
	_pull(frames, 0)
	_run(sim, frames, 1)
	assert_eq(sim.bullets.owned_by(0), 1)


func test_the_rod_kills_through_a_wall() -> void:
	var sim := _game(Vector2(6.25, 10.0))
	_run(sim, _frames(sim), 1)
	assert_false(sim.tanks[1].alive, "duvarın ardındaki rakip")
	assert_true(sim.tanks[0].alive)
	assert_eq(sim.tanks[0].drill_ticks, 0, "ilk rakipte biter")


func test_the_rod_does_not_reach_far() -> void:
	var sim := _game(Vector2(7.2, 10.0))
	_run(sim, _frames(sim), 10)
	assert_true(sim.tanks[1].alive)


func test_turning_sweeps_the_rod_into_an_opponent() -> void:
	var sim := _game(Vector2(5.5, 10.8), [])
	var frames := _frames(sim)
	_run(sim, frames, 1)
	assert_true(sim.tanks[1].alive, "henüz o yöne bakmıyor")
	frames[0].turn = 1
	_run(sim, frames, 60)
	assert_false(sim.tanks[1].alive)


func test_an_instant_turn_sweeps_the_arc_it_crosses() -> void:
	var sim := _game(Vector2(5.5, 10.8), [])
	sim.tanks[0].prev_turret_angle = 0.0
	sim.tanks[0].turret_angle = PI * 0.9
	sim.drill.update(sim, PackedByteArray([1, 1]))
	assert_false(sim.tanks[1].alive)


func test_one_drill_kills_at_most_one_opponent() -> void:
	var sim := _game(Vector2(6.25, 9.85))
	sim.add_tank(6.25, 10.15, PI / 2.0)
	_run(sim, _frames(sim), 20)
	var dead := 0
	for tank in sim.tanks:
		dead += 0 if tank.alive else 1
	assert_eq(dead, 1)


func test_a_shielded_opponent_survives_and_the_drill_goes_on() -> void:
	var sim := _game(Vector2(6.25, 10.0))
	sim.give_weapon(1, Weapon.Kind.SHIELD)
	_run(sim, _frames(sim), 5)
	assert_true(sim.tanks[1].alive)
	assert_gt(sim.tanks[0].drill_ticks, 0)


func test_the_drill_runs_out() -> void:
	var sim := _game(Vector2(15.0, 15.0))
	_run(sim, _frames(sim), 720)
	assert_eq(sim.tanks[0].drill_ticks, 0)


func test_the_remaining_time_is_part_of_the_state() -> void:
	var a := _game(Vector2(15.0, 15.0))
	var b := _game(Vector2(15.0, 15.0))
	b.tanks[0].drill_ticks -= 1
	assert_ne(a.state_hash(), b.state_hash())
