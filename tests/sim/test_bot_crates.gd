extends BotTestBase
## BOTS: silahsız bot yakınındaki kutuya yürür.


func _scene(crate: Vector2) -> Simulation:
	var sim := Simulation.new(_config(), _box(Vector2i(12, 7)), 5)
	sim.pickups.kinds = PackedInt32Array([Weapon.Kind.SHIELD])
	sim.pickups.countdown = 100000
	sim.add_tank(5.5, 3.5, 0.0)
	# Rakip uzakta ve arada duvar yok sayılacak kadar geride.
	sim.add_tank(11.5, 0.5, PI)
	sim.pickups.place(crate.x, crate.y)
	return sim


func _takes(sim: Simulation, ticks: int) -> bool:
	var squad := _squad(sim, [0], ["normal"], 5)
	var frames: Array[InputFrame] = [InputFrame.new(), InputFrame.new()]
	# Bot atış bulduğunda önce ateş eder; mermi hakkı dolunca yürür. Kimse ölmesin.
	for tank in sim.tanks:
		tank.immortal = true
	for tick in ticks:
		squad.update(sim, frames)
		sim.step(frames)
		if sim.tanks[0].shield_ticks > 0:
			return true
	return false


func test_an_unarmed_bot_fetches_a_nearby_crate() -> void:
	assert_true(_takes(_scene(Vector2(2.5, 3.5)), 1800))


func test_a_far_crate_is_ignored() -> void:
	var sim := _scene(Vector2(0.5, 6.5))
	sim.tanks[0].place(10.5, 1.5, 0.0)
	assert_false(_takes(sim, 120))
