extends GutTest
## T-067: kural setleri (SPEC §6) ve "Özel" kurallar.


func _base() -> Config:
	return Config.load_default()


func _sim(rules: Config) -> Simulation:
	var maze := Maze.from_seed(Vector2i(12, 7), 3, rules.get_float_pair("grid.wall_removal_ratio"))
	var sim := Simulation.new(rules, MazeWalls.build(maze, 0.07), 3)
	Spawner.place_tanks(sim, 2, rules)
	return sim


func _idle(sim: Simulation) -> Array[InputFrame]:
	var frames: Array[InputFrame] = []
	for i in sim.tanks.size():
		frames.append(InputFrame.new())
	return frames


func _crates_seen(sim: Simulation, seconds: int) -> int:
	var frames := _idle(sim)
	var seen := 0
	for tick in seconds * 120:
		sim.step(frames)
		for e in sim.events.count:
			if sim.events.type[e] == EventQueue.Type.PICKUP_SPAWN:
				seen += 1
	return seen


func test_classic_keeps_the_balance_defaults() -> void:
	var rules := MatchRules.apply(_base(), "classic")
	assert_true(rules.is_valid(), "%s" % rules.errors)
	for path in ["bullet.speed", "bullet.lifetime", "tank.speed_forward", "round.end_delay"]:
		assert_eq(rules.get_float(path), _base().get_float(path), path)
	assert_eq(rules.get_int("bullet.max_per_tank"), 5)
	assert_eq(rules.get_string("pickups.frequency"), "normal")
	assert_true(rules.get_bool("pickups.enabled"))


func test_chaos_has_more_bullets_longer_life_and_frequent_crates() -> void:
	var rules := MatchRules.apply(_base(), "chaos")
	assert_true(rules.is_valid(), "%s" % rules.errors)
	assert_eq(rules.get_int("bullet.max_per_tank"), 8)
	assert_eq(rules.get_float("bullet.lifetime"), 15.0)
	var sim := _sim(rules)
	assert_eq(sim.gun.max_per_tank, 8)
	assert_eq(sim.bullets.lifetime_ticks, 1800)
	assert_almost_eq(sim.pickups.interval_scale, 0.6, 1e-12)


func test_bullets_only_never_spawns_a_crate() -> void:
	var sim := _sim(MatchRules.apply(_base(), "bullets_only"))
	assert_eq(_crates_seen(sim, 60), 0)
	assert_gt(_crates_seen(_sim(MatchRules.apply(_base(), "classic")), 60), 0)


func test_fast_scales_speeds_and_shortens_the_round_end() -> void:
	var rules := MatchRules.apply(_base(), "fast")
	assert_true(rules.is_valid(), "%s" % rules.errors)
	assert_almost_eq(
		rules.get_float("tank.speed_forward"), _base().get_float("tank.speed_forward") * 1.3, 1e-9
	)
	assert_almost_eq(
		rules.get_float("tank.speed_backward"), _base().get_float("tank.speed_backward") * 1.3, 1e-9
	)
	assert_almost_eq(rules.get_float("bullet.speed"), 3.5 * 1.3, 1e-9)
	assert_eq(rules.get_float("round.end_delay"), 0.5)


func test_the_base_config_is_never_changed() -> void:
	var base := _base()
	MatchRules.apply(base, "fast")
	MatchRules.apply(base, "chaos")
	assert_eq(base.get_float("bullet.speed"), 3.5)
	assert_eq(base.get_int("bullet.max_per_tank"), 5)


func test_custom_defaults_equal_classic() -> void:
	var values := MatchRules.custom_values(_base(), {})
	assert_eq(
		values,
		{
			"max_bullets": 5,
			"lifetime": 10,
			"tank_speed": 100,
			"bullet_speed": 100,
			"frequency": "normal",
		}
	)


func test_custom_values_reach_the_simulation() -> void:
	var rules := (
		MatchRules
		. apply(
			_base(),
			"custom",
			{
				"max_bullets": 2,
				"lifetime": 4,
				"tank_speed": 50,
				"bullet_speed": 150,
				"frequency": "rare",
			}
		)
	)
	assert_true(rules.is_valid(), "%s" % rules.errors)
	var sim := _sim(rules)
	assert_eq(sim.gun.max_per_tank, 2)
	assert_eq(sim.bullets.lifetime_ticks, 480)
	assert_almost_eq(sim.physics.speed_forward, _base().get_float("tank.speed_forward") * 0.5, 1e-9)
	assert_almost_eq(sim.gun.bullet_speed, 5.25, 1e-9)
	assert_almost_eq(sim.pickups.interval_scale, 1.6, 1e-12)


func test_hostile_custom_values_are_repaired() -> void:
	var values := (
		MatchRules
		. custom_values(
			_base(),
			{
				"max_bullets": 999,
				"lifetime": -5,
				"tank_speed": "fast",
				"bullet_speed": 1e30,
				"frequency": "never",
			}
		)
	)
	assert_eq(
		values,
		{
			"max_bullets": 12,
			"lifetime": 3,
			"tank_speed": 100,
			"bullet_speed": 150,
			"frequency": "normal",
		}
	)
