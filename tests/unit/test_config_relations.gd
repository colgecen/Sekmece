extends ConfigTestBase
## U-CFG-1 (3/3): alanlar arası ilişkiler ve kural seti içerikleri.


func test_rejects_size_preset_outside_min_max() -> void:
	_assert_rejected_naming(
		_assign(_raw(), "grid.size_presets.small", [3, 2]), "size_presets.small"
	)
	_assert_rejected_naming(
		_assign(_raw(), "grid.size_presets.huge", [60, 30]), "size_presets.huge"
	)


func test_rejects_min_size_larger_than_max_size() -> void:
	_assert_rejected_naming(_assign(_raw(), "grid.min_size", [50, 30]), "grid.min_size")


func test_rejects_default_size_that_is_not_a_preset() -> void:
	_assert_rejected_naming(_assign(_raw(), "grid.default_size", "gigantic"), "grid.default_size")


func test_rejects_target_defaults_outside_bounds() -> void:
	_assert_rejected_naming(_assign(_raw(), "round.target_default", 5000), "round.target_default")
	_assert_rejected_naming(
		_assign(_raw(), "round.target_presets", [5, 2000]), "round.target_presets"
	)
	_assert_rejected_naming(_assign(_raw(), "round.target_min", 2000), "round.target_min")


func test_rejects_default_difficulty_that_does_not_exist() -> void:
	_assert_rejected_naming(
		_assign(_raw(), "bots.default_difficulty", "nightmare"), "bots.default_difficulty"
	)


func test_rejects_bad_preset_contents() -> void:
	_assert_rejected_naming(
		_assign(_raw(), "presets.chaos.bullet.nonsense", 1.0), "presets.chaos.bullet.nonsense"
	)
	_assert_rejected_naming(
		_assign(_raw(), "presets.chaos.bullet.lifetime", -1.0), "presets.chaos.bullet.lifetime"
	)
	_assert_rejected_naming(
		_assign(_raw(), "presets.chaos.pickups.frequency", "never"),
		"presets.chaos.pickups.frequency"
	)
	_assert_rejected_naming(
		_assign(_raw(), "presets.chaos.nosuchsection", {"a": 1}), "presets.chaos.nosuchsection"
	)
	_assert_rejected_naming(
		_assign(_raw(), "presets.fast.tank.speed_scale", 0.0), "presets.fast.tank.speed_scale"
	)
