extends GutTest
## T-055: maç ayarının kuralları (SPEC §3): sınırlar, kayıt gidiş-dönüşü, renkler.


func _config() -> Config:
	return Config.load_default()


func test_defaults() -> void:
	var setup := MatchConfig.defaults(_config())
	assert_eq([setup.humans, setup.bots], [2, 0], "botlar gelene kadar iki insan")
	assert_eq(setup.target, 10)
	assert_eq(setup.size, "medium")
	assert_eq([setup.difficulty, setup.preset, setup.seed_code], ["normal", "classic", ""])
	assert_eq(setup.problem(_config()), "")


func test_total_tanks_are_limited_to_eight_and_at_least_two() -> void:
	var setup := MatchConfig.defaults(_config())
	setup.humans = 4
	setup.bots = 5
	assert_eq(setup.problem(_config()), "setup.too_many")
	setup.humans = 1
	setup.bots = 0
	assert_eq(setup.problem(_config()), "setup.too_few")


func test_invalid_map_code_blocks_the_start() -> void:
	var setup := MatchConfig.defaults(_config())
	setup.seed_code = "ABC"
	assert_eq(setup.problem(_config()), "setup.seed_invalid")
	setup.seed_code = "7K3M-9QX2"
	assert_eq(setup.problem(_config()), "")
	assert_eq(setup.seed_value(0), SeedCode.decode("7K3M9QX2"), "tire yok sayılır")


func test_random_seed_is_used_when_no_code_is_given() -> void:
	assert_eq(MatchConfig.defaults(_config()).seed_value(1234), 1234)


func test_map_size_follows_preset_or_custom_limits() -> void:
	var setup := MatchConfig.defaults(_config())
	assert_eq(setup.map_size(_config()), Vector2i(12, 7))
	setup.size = "huge"
	assert_eq(setup.map_size(_config()), Vector2i(28, 16))
	setup.size = "custom"
	setup.custom_size = Vector2i(100, 1)
	assert_eq(setup.map_size(_config()), Vector2i(40, 4))


func test_round_trip_through_the_settings_dictionary() -> void:
	var setup := MatchConfig.defaults(_config())
	setup.humans = 3
	setup.bots = 4
	setup.target = 250
	setup.size = "custom"
	setup.custom_size = Vector2i(9, 6)
	setup.difficulty = "hard"
	setup.preset = "chaos"
	setup.seed_code = "7K3M9QX2"
	setup.colors[1] = Color("#336699")
	var loaded := MatchConfig.from_dict(_config(), setup.to_dict())
	assert_eq(loaded.to_dict(), setup.to_dict())


func test_hostile_saved_values_are_repaired() -> void:
	var loaded := (
		MatchConfig
		. from_dict(
			_config(),
			{
				"humans": 99,
				"bots": -3,
				"target": 5000,
				"size": "gigantic",
				"difficulty": 7,
				"preset": "x",
				"seed": 5,
				"colors": ["nope", 3],
				"custom_size": "big",
			}
		)
	)
	assert_eq([loaded.humans, loaded.bots, loaded.target], [4, 0, 1000])
	assert_eq([loaded.size, loaded.difficulty, loaded.preset], ["medium", "normal", "classic"])
	assert_eq(loaded.colors.size(), 4)
	assert_eq(
		MatchConfig.from_dict(_config(), {}).to_dict(), MatchConfig.defaults(_config()).to_dict()
	)


func test_tank_colors_cover_bots_and_never_clash() -> void:
	var setup := MatchConfig.defaults(_config())
	setup.humans = 2
	setup.bots = 6
	setup.colors[1] = setup.colors[0]
	var colors := setup.tank_colors()
	assert_eq(colors.size(), 8)
	for i in 8:
		for j in range(i + 1, 8):
			assert_gte(ColorRules.delta_e(colors[i], colors[j]), ColorRules.MIN_DELTA)
