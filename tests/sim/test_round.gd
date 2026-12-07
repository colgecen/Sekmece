extends TankTestBase
## S-ROUND-1 (tur sonu, beraberlik) ve S-ROUND-3 (yerleşim).


func _sim(tank_count: int) -> Simulation:
	var sim := Simulation.new(_config(), _box(Vector2i(12, 7)), 1)
	for i in tank_count:
		sim.add_tank(i * 2.0 + 1.0, 1.0, 0.0)
	return sim


func _idle(sim: Simulation) -> Array[InputFrame]:
	var frames: Array[InputFrame] = []
	for i in sim.tanks.size():
		frames.append(InputFrame.new())
	return frames


## Tur bitene kadar kaç tick sürdüğünü döner (bitmezse -1).
func _run(sim: Simulation, state: RoundState, limit: int = 1000) -> int:
	var frames := _idle(sim)
	for tick in limit:
		sim.step(frames)
		if state.update(sim):
			return tick + 1
	return -1


func _state(sim: Simulation, scale: float = -1.0) -> RoundState:
	var slow := _config().get_float("round.slowmo_scale") if scale < 0.0 else scale
	return RoundState.new(_config(), sim.tanks.size(), slow)


func test_round_goes_on_while_two_are_alive() -> void:
	var sim := _sim(3)
	sim.tanks[2].alive = false
	assert_eq(_run(sim, _state(sim)), -1)


func test_last_survivor_wins_after_the_slow_motion_second() -> void:
	var sim := _sim(3)
	sim.tanks[0].alive = false
	sim.tanks[2].alive = false
	var state := _state(sim)
	# 1.0 sn gerçek süre x 0.3 ağır çekim = 36 tick.
	assert_eq(_run(sim, state), 36)
	assert_eq(state.winner, 1)
	assert_false(state.update(sim), "bitiş bir kez bildirilir")


func test_delay_is_one_real_second_without_slow_motion() -> void:
	var sim := _sim(2)
	sim.tanks[0].alive = false
	assert_eq(_run(sim, _state(sim, 1.0)), 120)


func test_simultaneous_death_is_a_draw() -> void:
	var sim := _sim(2)
	sim.tanks[0].alive = false
	sim.tanks[1].alive = false
	var state := _state(sim)
	assert_eq(_run(sim, state), 36)
	assert_eq(state.winner, -1)


func test_survivor_dying_during_the_delay_makes_it_a_draw_and_restarts_it() -> void:
	var sim := _sim(2)
	sim.tanks[0].alive = false
	var state := _state(sim)
	assert_eq(_run(sim, state, 30), -1)
	assert_true(state.is_ending())
	sim.tanks[1].alive = false
	assert_eq(_run(sim, state), 36, "son ölümden sonra tam süre")
	assert_eq(state.winner, -1)


func test_single_tank_round_only_ends_when_it_dies() -> void:
	var sim := _sim(1)
	var state := _state(sim)
	assert_eq(_run(sim, state, 200), -1)
	sim.tanks[0].alive = false
	assert_eq(_run(sim, state), 36)


## Yerleşimi kurar; en yakın iki tankın uzaklığını döner, duvara giren olursa -1.
func _closest(size: Vector2i, count: int, seed_value: int) -> float:
	var sim := Simulation.new(_config(), _map(size, seed_value), seed_value)
	Spawner.place_tanks(sim, count, _config())
	var closest := INF
	for i in count:
		if (
			sim.physics.overlaps_walls(sim.tanks[i], sim.walls)
			or _embedded(sim.walls, sim.tanks[i])
		):
			return -1.0
		for j in range(i + 1, count):
			var dx := sim.tanks[i].x - sim.tanks[j].x
			var dy := sim.tanks[i].y - sim.tanks[j].y
			closest = minf(closest, sqrt(dx * dx + dy * dy))
	return closest


func test_tanks_spawn_three_cells_apart_on_a_thousand_maps() -> void:
	var sizes: Array[Vector2i] = [
		Vector2i(8, 5), Vector2i(12, 7), Vector2i(18, 10), Vector2i(28, 16)
	]
	var failures: Array[String] = []
	for seed_value in 1000:
		var size := sizes[seed_value % sizes.size()]
		var count := 2 + seed_value % 3
		var closest := _closest(size, count, seed_value)
		if closest < 3.0:
			failures.append("seed=%d %s tank=%d en yakın=%.2f" % [seed_value, size, count, closest])
	assert_eq(failures.size(), 0, "%s" % [failures.slice(0, 5)])


func test_eight_tanks_fit_at_three_cells_on_medium_and_larger_maps() -> void:
	for seed_value in 100:
		assert_gte(_closest(Vector2i(18, 10), 8, seed_value), 3.0, "seed=%d" % seed_value)


func test_crowded_small_map_still_places_everyone_apart() -> void:
	# 6x4'e 8 tank 3 hücre arayla sığmaz: mesafe gevşer ama kimse üst üste gelmez.
	var worst := INF
	for seed_value in 100:
		worst = minf(worst, _closest(Vector2i(6, 4), 8, seed_value))
	gut.p("6x4, 8 tank: en yakın çift %.2f hücre" % worst)
	assert_gte(worst, 1.0)


func test_spawn_is_deterministic() -> void:
	var a := Simulation.new(_config(), _map(Vector2i(12, 7), 3), 3)
	var b := Simulation.new(_config(), _map(Vector2i(12, 7), 3), 3)
	Spawner.place_tanks(a, 4, _config())
	Spawner.place_tanks(b, 4, _config())
	assert_eq(a.state_hash(), b.state_hash())
