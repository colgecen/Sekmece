extends WeaponTestBase
## T-112: silah kutuları her elde değil, 3-5 elde bir gelir.


func _rounds_with_crates(rules: Config, seed_value: int, count: int) -> Array[int]:
	var list: Array[int] = []
	for number in range(1, count + 1):
		if MatchState.is_crate_round(rules, seed_value, number):
			list.append(number)
	return list


func test_crate_rounds_are_three_to_five_apart() -> void:
	var gaps := {}
	for seed_value in 40:
		var previous := 0
		for number in _rounds_with_crates(_config(), seed_value, 60):
			var gap := number - previous
			assert_between(gap, 3, 5, "tohum=%d" % seed_value)
			gaps[gap] = true
			previous = number
		assert_gt(previous, 55, "sona kadar sürer")
	assert_eq(gaps.size(), 3, "aralık değişir")


func test_the_same_match_gives_the_same_rounds() -> void:
	assert_eq(_rounds_with_crates(_config(), 9, 40), _rounds_with_crates(_config(), 9, 40))


func test_chaos_has_crates_every_round() -> void:
	var rules := MatchRules.apply(_config(), "chaos", {})
	assert_eq(_rounds_with_crates(rules, 3, 10).size(), 10)


func test_a_recording_remembers_whether_the_round_had_crates() -> void:
	var colors := PackedStringArray(["ff0000", "00ff00"])
	var bots := PackedStringArray(["", "hard"])
	for crates: bool in [false, true]:
		var replay := Replay.start("1", _config(), "classic", {}, Vector2i(8, 5), 4, colors, bots)
		replay.crates = crates
		var loaded := Replay.from_bytes(replay.to_bytes())
		assert_eq(loaded.crates, crates)
		var sim := loaded.create_simulation(_config())
		assert_eq(sim.pickups.kinds.is_empty(), not crates)
		if crates:
			assert_eq(sim.pickups.countdown, 360, "ilk kutu 3 sn'de")
