extends BotTestBase
## BOTS: matkaplı bot rakibine döner; matkaplı rakipten bot uzaklaşır.


func _pair(gap: float, drill_owner: int) -> Simulation:
	var sim := Simulation.new(_config(), _box(Vector2i(8, 5)), 3)
	sim.pickups.kinds = PackedInt32Array()
	sim.add_tank(3.0, 2.5, PI / 2.0)
	sim.add_tank(3.0 + gap, 2.5, PI / 2.0)
	sim.give_weapon(drill_owner, Weapon.Kind.DRILL)
	return sim


func _drive_bots(sim: Simulation, seats: Array, ticks: int) -> void:
	var levels: Array = []
	for seat in seats:
		levels.append("hard")
	var squad := _squad(sim, seats, levels, 3)
	var frames: Array[InputFrame] = [InputFrame.new(), InputFrame.new()]
	for tick in ticks:
		squad.update(sim, frames)
		sim.step(frames)


func test_a_bot_with_the_drill_turns_it_on_a_near_opponent() -> void:
	var sim := _pair(0.75, 0)
	_drive_bots(sim, [0], 120)
	assert_false(sim.tanks[1].alive)


func test_a_bot_backs_away_from_an_opposing_drill() -> void:
	var sim := _pair(0.9, 1)
	sim.tanks[0].angle = 0.0
	sim.tanks[0].turret_angle = 0.0
	sim.tanks[1].turret_angle = PI / 2.0
	_drive_bots(sim, [0], 60)
	var gap := Vector2(sim.tanks[0].x - sim.tanks[1].x, sim.tanks[0].y - sim.tanks[1].y).length()
	assert_gt(gap, 1.1)
