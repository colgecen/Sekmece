extends BotTestBase
## T-072: bot denetleyicisi (BOTS §1-2): saldırı, konumlanma, zorluk, determinizm.


func test_normal_bot_hits_a_still_tank_in_a_closed_corridor_within_ten_seconds() -> void:
	var failures: Array[String] = []
	var slowest := 0
	for case in 40:
		var rng := Pcg32.new(400 + case)
		var sim := _arena(Vector2i(8, 1))
		sim.add_tank(0.5, 0.5, rng.next_float() * TAU)
		sim.add_tank(5.5 + rng.next_float() * 2.0, 0.5, rng.next_float() * TAU)
		var squad := _squad(sim, [0], ["normal"], case)
		var ticks := _play(
			sim, squad, _frames(sim), 1200, func() -> bool: return not sim.tanks[1].alive
		)
		slowest = maxi(slowest, ticks)
		if sim.tanks[1].alive:
			failures.append("durum=%d" % case)
	gut.p("en yavaş isabet: %.1f sn" % (slowest / 120.0))
	assert_eq(failures, [], "%s" % [failures])


func test_bot_finds_and_kills_a_still_tank_across_a_maze() -> void:
	var alive: Array[int] = []
	var self_kills := 0
	for map_seed in 30:
		var sim := _duel(Vector2i(8, 5), map_seed)
		var squad := _squad(sim, [0], ["normal"], map_seed)
		_play(
			sim,
			squad,
			_frames(sim),
			120 * 40,
			func() -> bool: return not (sim.tanks[0].alive and sim.tanks[1].alive)
		)
		if sim.tanks[1].alive:
			alive.append(map_seed)
		if not sim.tanks[0].alive:
			self_kills += 1
	gut.p("öldürülemeyen harita: %s, kendini vurma: %d/30" % [alive, self_kills])
	assert_lte(alive.size(), 3)


func test_bots_use_only_the_classic_controls() -> void:
	var sim := _duel(Vector2i(8, 5), 3)
	var squad := _squad(sim, [0, 1], ["hard", "easy"])
	var frames := _frames(sim)
	var odd := 0
	for tick in 600:
		squad.update(sim, frames)
		for frame in frames:
			if frame.move_x != 0 or frame.move_y != 0 or not is_nan(frame.aim_angle):
				odd += 1
		sim.step(frames)
	assert_eq(odd, 0)


func test_same_seed_same_game() -> void:
	var hashes: Array[int] = []
	for run in 2:
		var sim := _duel(Vector2i(12, 7), 9, 4, true)
		var squad := _squad(sim, [0, 1, 2, 3], ["easy", "normal", "hard", "hard"], 5)
		_play(sim, squad, _frames(sim), 1800, func() -> bool: return false)
		hashes.append(sim.state_hash())
	assert_eq(hashes[0], hashes[1])


func test_no_shot_before_the_reaction_time() -> void:
	for difficulty: String in ["easy", "normal", "hard"]:
		var sim := _arena(Vector2i(10, 3))
		sim.add_tank(1.5, 1.5, 0.0)
		sim.add_tank(7.5, 1.5, PI / 2.0)
		var squad := _squad(sim, [0], [difficulty])
		var profile := squad.bots[0].profile
		var first := _play(
			sim,
			squad,
			_frames(sim),
			360,
			func() -> bool: return _count_events(sim, EventQueue.Type.FIRE) > 0
		)
		assert_gte(first, profile.reaction_ticks, difficulty)
		assert_lt(first, 360, difficulty)


func test_does_not_shoot_a_wall_that_returns_the_bullet() -> void:
	var sim := _arena(Vector2i(3, 1))
	sim.add_tank(1.5, 0.5, 0.0)
	var squad := _squad(sim, [0], ["hard"])
	assert_false(squad.finder.is_safe(sim.tanks[0], 0.0, 2.0), "karşı duvardan geri gelir")
	assert_false(squad.finder.is_safe(sim.tanks[0], PI, 2.0))
	var open := _arena(Vector2i(20, 20))
	open.add_tank(10.0, 10.0, 0.0)
	var far := _squad(open, [0], ["hard"])
	assert_true(far.finder.is_safe(open.tanks[0], 0.3, 2.0))


func test_shot_search_finds_a_bank_shot_around_a_wall() -> void:
	# Arada duvar var; üstteki boşluktan tek sekmeyle ulaşılabilir.
	var sim := _arena(Vector2i(5, 3), [["v", 2, 1], ["v", 2, 2]])
	sim.add_tank(0.7, 1.5, 0.0)
	sim.add_tank(4.3, 1.5, 0.0)
	var squad := _squad(sim, [0], ["hard"])
	var me := sim.tanks[0]
	var other := sim.tanks[1]
	assert_false(squad.finder.reaches(me, other, 0.0, 3, 3.0, 0.0), "doğrudan yol kapalı")
	var found := 0
	for step in 360:
		if squad.finder.reaches(me, other, deg_to_rad(step), 3, 3.0, 0.0):
			found += 1
	assert_gt(found, 0)


func test_difficulty_profiles_follow_the_spec_table() -> void:
	var easy := BotProfile.from_config(_config(), "easy")
	var normal := BotProfile.from_config(_config(), "normal")
	var hard := BotProfile.from_config(_config(), "hard")
	assert_eq([easy.reaction_ticks, normal.reaction_ticks, hard.reaction_ticks], [54, 30, 14])
	assert_eq([easy.predict_bounces, normal.predict_bounces, hard.predict_bounces], [1, 2, 3])
	assert_eq([easy.think_period, normal.think_period, hard.think_period], [12, 6, 4])
	assert_almost_eq(hard.aim_error, deg_to_rad(1.5), 1e-12)


## Duran hedefe karşı oynar; botun yerinde sayıp ateş de etmediği en uzun süre (tick) ve
## hedefin ölüp ölmediği.
func _against_a_still_tank(sim: Simulation, difficulty: String, seed_value: int) -> Array:
	var squad := _squad(sim, [0], [difficulty], seed_value)
	var frames := _frames(sim)
	var bot := sim.tanks[0]
	var anchor := Vector2(bot.x, bot.y)
	var idle := 0
	var longest := 0
	for tick in 120 * 90:
		squad.update(sim, frames)
		sim.step(frames)
		idle += 1
		var moved := anchor.distance_to(Vector2(bot.x, bot.y)) > 0.2
		if moved or _count_events(sim, EventQueue.Type.FIRE) > 0:
			anchor = Vector2(bot.x, bot.y)
			idle = 0
		longest = maxi(longest, idle)
		if not bot.alive or not sim.tanks[1].alive:
			break
	return [longest, not sim.tanks[1].alive or not bot.alive]


func test_bot_never_freezes_against_a_still_tank() -> void:
	var frozen: Array[String] = []
	for difficulty: String in ["easy", "normal", "hard"]:
		for map_seed in 80:
			var sim := _duel(Vector2i(12, 7), map_seed)
			var result := _against_a_still_tank(sim, difficulty, map_seed)
			if result[0] > 120 * 8 or not result[1]:
				frozen.append(
					"%s harita=%d boşta=%.1f sn" % [difficulty, map_seed, result[0] / 120.0]
				)
	gut.p("donan: %d %s" % [frozen.size(), frozen.slice(0, 6)])
	assert_eq(frozen.size(), 0)


func test_bot_walks_around_a_wall_to_a_tank_right_behind_it() -> void:
	# İki tank bir duvarın iki yüzünde, yan yana: düz uzaklık küçük, yol uzun.
	var frozen := 0
	for case in 20:
		var walls: Array = []
		for y in 4:
			walls.append(["v", 3, y])
		var sim := _arena(Vector2i(6, 5), walls)
		sim.add_tank(2.76, 0.5 + case * 0.05, PI / 2.0)
		sim.add_tank(3.24, 0.5 + case * 0.05, PI / 2.0)
		var result := _against_a_still_tank(sim, "normal", case)
		if result[0] > 120 * 8 or not result[1]:
			frozen += 1
	assert_eq(frozen, 0)


## İncelemede bulunan tur: bot atamayacağı bir atışa nişan alıp yerinde kalıyordu
## (hedefi vurup sonra kendine dönecek yol).
func test_bot_does_not_stand_aiming_at_a_shot_it_refuses_to_take() -> void:
	var base := _config()
	var recording := Replay.start(
		"x",
		base,
		"bullets_only",
		{},
		Vector2i(12, 7),
		7,
		PackedStringArray(["ffffff", "ffffff"]),
		PackedStringArray(["", "hard"])
	)
	var sim := recording.create_simulation(base)
	var squad := BotSquad.new(
		recording.rules_from(base), sim.walls, 7, PackedInt32Array([1]), PackedStringArray(["hard"])
	)
	var ticks := _play(
		sim, squad, _frames(sim), 120 * 60, func() -> bool: return sim.alive_count() < 2
	)
	assert_lt(ticks, 120 * 60, "duran oyuncuya karşı tur biter")


## İncelemede kalan turlar: bot rakibin yanında sonsuz kurtulma manevrasına giriyordu.
func test_bot_does_not_loop_in_its_unstick_manoeuvre() -> void:
	var base := _config()
	for case: Array in [["easy", 107], ["easy", 235], ["normal", 235]]:
		var recording := Replay.start(
			"x",
			base,
			"bullets_only",
			{},
			Vector2i(12, 7),
			case[1],
			PackedStringArray(["ffffff", "ffffff"]),
			PackedStringArray(["", case[0]])
		)
		var sim := recording.create_simulation(base)
		var squad := BotSquad.new(
			recording.rules_from(base),
			sim.walls,
			case[1],
			PackedInt32Array([1]),
			PackedStringArray([case[0]])
		)
		var ticks := _play(
			sim, squad, _frames(sim), 120 * 90, func() -> bool: return sim.alive_count() < 2
		)
		assert_lt(ticks, 120 * 90, "%s tohum=%d" % case)
