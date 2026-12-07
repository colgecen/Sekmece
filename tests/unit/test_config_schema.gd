extends ConfigTestBase
## U-CFG-1 (2/3): eksik, negatif, tür ve şema dışı alanlar alan adıyla reddedilir.


func test_rejects_missing_leaf_field() -> void:
	_assert_rejected_naming(_remove(_raw(), "bullet.speed"), "bullet.speed")


func test_rejects_missing_section() -> void:
	_assert_rejected_naming(_remove(_raw(), "weapons"), "weapons")


func test_rejects_missing_nested_weapon_field() -> void:
	_assert_rejected_naming(
		_remove(_raw(), "weapons.homing.flow_refresh_ticks"), "flow_refresh_ticks"
	)


func test_rejects_missing_required_named_entry() -> void:
	_assert_rejected_naming(_remove(_raw(), "bots.difficulties.hard"), "difficulties.hard")
	_assert_rejected_naming(_remove(_raw(), "grid.size_presets.huge"), "size_presets.huge")
	_assert_rejected_naming(
		_remove(_raw(), "pickups.frequency_scale.often"), "frequency_scale.often"
	)
	_assert_rejected_naming(_remove(_raw(), "presets.fast"), "presets.fast")


func test_rejects_negative_numbers() -> void:
	_assert_rejected_naming(_assign(_raw(), "tank.speed_forward", -1.5), "tank.speed_forward")
	_assert_rejected_naming(_assign(_raw(), "bullet.lifetime", -10.0), "bullet.lifetime")
	_assert_rejected_naming(_assign(_raw(), "bullet.self_hit_grace", -0.1), "bullet.self_hit_grace")
	_assert_rejected_naming(
		_assign(_raw(), "weapons.shield.duration", -4.0), "weapons.shield.duration"
	)
	_assert_rejected_naming(
		_assign(_raw(), "bots.difficulties.easy.reaction", -0.1), "difficulties.easy.reaction"
	)


func test_rejects_zero_where_positive_is_required() -> void:
	_assert_rejected_naming(_assign(_raw(), "bullet.speed", 0.0), "bullet.speed")
	_assert_rejected_naming(_assign(_raw(), "bullet.max_per_tank", 0), "bullet.max_per_tank")
	_assert_rejected_naming(_assign(_raw(), "sim.tick_hz", 0), "sim.tick_hz")
	_assert_rejected_naming(_assign(_raw(), "grid.wall_thickness", 0.0), "grid.wall_thickness")


func test_accepts_zero_where_zero_is_meaningful() -> void:
	# Kendini vurma gecikmesi ve tur bitiş gecikmesi 0 olabilir (gecikme yok).
	var data := _assign(_assign(_raw(), "bullet.self_hit_grace", 0.0), "round.end_delay", 0.0)
	assert_eq(_errors_of(data).size(), 0, "%s" % [_errors_of(data)])


func test_rejects_slowmo_scale_outside_zero_one() -> void:
	_assert_rejected_naming(_assign(_raw(), "round.slowmo_scale", 0.0), "round.slowmo_scale")
	_assert_rejected_naming(_assign(_raw(), "round.slowmo_scale", 1.5), "round.slowmo_scale")


func test_rejects_bad_wall_removal_ratio() -> void:
	_assert_rejected_naming(
		_assign(_raw(), "grid.wall_removal_ratio", [0.30, 0.20]), "wall_removal_ratio"
	)
	_assert_rejected_naming(
		_assign(_raw(), "grid.wall_removal_ratio", [-0.1, 0.2]), "wall_removal_ratio"
	)
	_assert_rejected_naming(
		_assign(_raw(), "grid.wall_removal_ratio", [0.2, 1.5]), "wall_removal_ratio"
	)
	_assert_rejected_naming(_assign(_raw(), "grid.wall_removal_ratio", [0.2]), "wall_removal_ratio")


func test_rejects_wrong_types() -> void:
	_assert_rejected_naming(_assign(_raw(), "bullet.speed", "fast"), "bullet.speed")
	_assert_rejected_naming(
		_assign(_raw(), "bullet.auto_fire_default", 1), "bullet.auto_fire_default"
	)
	_assert_rejected_naming(
		_assign(_raw(), "bots.default_difficulty", 3), "bots.default_difficulty"
	)
	_assert_rejected_naming(_assign(_raw(), "grid.min_size", "6x4"), "grid.min_size")
	_assert_rejected_naming(_assign(_raw(), "grid.min_size", [6.5, 4]), "grid.min_size")
	_assert_rejected_naming(
		_assign(_raw(), "round.target_presets", [5, "10"]), "round.target_presets"
	)
	_assert_rejected_naming(_assign(_raw(), "round.target_presets", []), "round.target_presets")
	_assert_rejected_naming(_assign(_raw(), "tank", 5), "tank")


func test_rejects_fractional_value_for_integer_field() -> void:
	_assert_rejected_naming(_assign(_raw(), "sim.tick_hz", 120.5), "sim.tick_hz")
	_assert_rejected_naming(_assign(_raw(), "weapons.frag.shards", 16.25), "weapons.frag.shards")


func test_rejects_non_finite_numbers() -> void:
	_assert_rejected_naming(_assign(_raw(), "bullet.speed", INF), "bullet.speed")
	_assert_rejected_naming(_assign(_raw(), "bullet.radius", NAN), "bullet.radius")


func test_accepts_whole_float_for_integer_field() -> void:
	# JSON'da 120 ile 120.0 ayırt edilmez; Godot hepsini float okur.
	assert_eq(_errors_of(_assign(_raw(), "sim.tick_hz", 120.0)).size(), 0)


func test_rejects_unknown_fields() -> void:
	_assert_rejected_naming(_assign(_raw(), "bullet.speeed", 3.5), "bullet.speeed")
	_assert_rejected_naming(_assign(_raw(), "mystery", {}), "mystery")
	_assert_rejected_naming(_assign(_raw(), "weapons.laser.extra", 1), "weapons.laser.extra")
	_assert_rejected_naming(
		_assign(_raw(), "bots.difficulties.easy.luck", 1.0), "difficulties.easy.luck"
	)


func test_rejects_wrong_schema_version() -> void:
	_assert_rejected_naming(_assign(_raw(), "schema", 2), "schema")
