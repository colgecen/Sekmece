extends WeaponTestBase
## T-109: kutu geride kalanın, iki tank kaldığında baskı altındakinin yakınında doğar.

const THREE: Array = [Vector2(2.5, 2.5), Vector2(13.5, 2.5), Vector2(7.5, 7.5)]


func _game(places: Array, scores: Array, seed_value: int = 1) -> Simulation:
	var sim := Simulation.new(_config(), _box(Vector2i(16, 10)), seed_value)
	for at: Vector2 in places:
		sim.add_tank(at.x, at.y, 0.0)
	sim.pickups.scores = PackedInt32Array(scores)
	return sim


## İlk kutu doğana kadar oynatır; doğduğu nokta.
func _first_crate(sim: Simulation) -> Vector2:
	var frames := _frames(sim)
	for tick in 2400:
		sim.step(frames)
		if sim.pickups.count > 0:
			return Vector2(sim.pickups.x[0], sim.pickups.y[0])
	return Vector2(-1, -1)


func _steps(sim: Simulation, from: Vector2, tank: int) -> int:
	var field := FlowField.new()
	field.build(sim.walls.maze, Vector2i(floori(sim.tanks[tank].x), floori(sim.tanks[tank].y)))
	return field.distance(Vector2i(floori(from.x), floori(from.y)))


func test_the_crate_appears_near_the_lowest_score() -> void:
	for loser in 3:
		var scores := [5, 5, 5]
		scores[loser] = 1
		for seed_value in 15:
			var sim := _game(THREE, scores, seed_value)
			var crate := _first_crate(sim)
			var near := _steps(sim, crate, loser)
			assert_between(near, 2, 4, "tohum=%d" % seed_value)
			for other in 3:
				if other != loser:
					assert_gt(_steps(sim, crate, other), near, "rakipten uzak")


func test_with_two_left_the_one_under_fire_gets_it() -> void:
	var sim := _game([Vector2(2.5, 2.5), Vector2(13.5, 7.5)], [0, 9])
	# Skoru yüksek olanın üstünde rakip mermisi dönüyor: baskı skordan önce gelir.
	sim.bullets.spawn(13.5, 6.5, 0.001, 0.0, 0)
	assert_eq(sim.pickups.pick_target(sim), 1)


func test_without_pressure_the_lower_score_gets_it() -> void:
	var sim := _game([Vector2(2.5, 2.5), Vector2(13.5, 7.5)], [7, 2])
	assert_eq(sim.pickups.pick_target(sim), 1)


func test_own_bullets_are_not_pressure() -> void:
	var sim := _game([Vector2(2.5, 2.5), Vector2(13.5, 7.5)], [0, 9])
	sim.bullets.spawn(13.5, 6.5, 0.001, 0.0, 1)
	assert_eq(sim.pickups.pick_target(sim), 0)


func test_a_lone_tank_has_no_target() -> void:
	assert_eq(
		_game([Vector2(2.5, 2.5)], [0]).pickups.pick_target(_game([Vector2(2.5, 2.5)], [0])), -1
	)


func test_the_scores_are_part_of_a_replay() -> void:
	var colors := PackedStringArray(["ff0000", "00ff00"])
	var bots := PackedStringArray(["", "hard"])
	var replay := Replay.start("1", _config(), "classic", {}, Vector2i(8, 5), 4, colors, bots)
	replay.scores = PackedInt32Array([3, 8])
	var loaded := Replay.from_bytes(replay.to_bytes())
	assert_eq(loaded.scores, replay.scores)
	assert_eq(loaded.create_simulation(_config()).pickups.scores, replay.scores)
