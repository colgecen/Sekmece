extends ConfigTestBase
## U-CFG-1 (1/3): gerçek dosya, erişimciler ve dosya düzeyi hatalar.


func test_shipped_balance_json_is_valid() -> void:
	var cfg := Config.load_file(BALANCE_PATH)
	assert_true(cfg.is_valid(), "balance.json geçerli olmalı: %s" % [cfg.errors])
	assert_eq(cfg.errors.size(), 0)


func test_load_default_reads_the_shipped_file() -> void:
	assert_true(Config.load_default().is_valid())


func test_typed_accessors_read_values_from_the_file() -> void:
	var cfg := Config.load_default()
	# Beklenen değerler dosyadan bağımsız elle yazıldı: dosya değişirse bu test bilerek kırılır.
	assert_eq(cfg.get_int("sim.tick_hz"), 120)
	assert_almost_eq(cfg.get_float("bullet.speed"), 3.5, 1e-12)
	assert_almost_eq(cfg.get_float("grid.wall_thickness"), 0.07, 1e-12)
	assert_eq(cfg.get_bool("bullet.auto_fire_default"), false)
	assert_eq(cfg.get_string("bots.default_difficulty"), "normal")
	assert_eq(cfg.get_int_pair("grid.size_presets.medium"), Vector2i(12, 7))
	assert_eq(cfg.get_int_pair("grid.max_size"), Vector2i(40, 22))
	assert_eq(cfg.get_int_array("round.target_presets"), [5, 10, 20])
	var ratio := cfg.get_float_pair("grid.wall_removal_ratio")
	assert_almost_eq(ratio[0], 0.20, 1e-12)
	assert_almost_eq(ratio[1], 0.30, 1e-12)


func test_has_path_distinguishes_present_and_absent() -> void:
	var cfg := Config.load_default()
	assert_true(cfg.has_path("weapons.frag.shards"))
	assert_false(cfg.has_path("weapons.frag.nope"))


func test_missing_file_reports_path() -> void:
	var cfg := Config.load_file("res://data/does_not_exist.json")
	assert_false(cfg.is_valid())
	assert_true(cfg.errors[0].contains("does_not_exist.json"), "%s" % [cfg.errors])


func test_invalid_json_text_is_reported() -> void:
	var cfg := Config.from_text('{ "schema": 1, ')
	assert_false(cfg.is_valid())
	assert_gt(cfg.errors.size(), 0)


func test_non_object_root_is_reported() -> void:
	var cfg := Config.from_text("[1, 2, 3]")
	assert_false(cfg.is_valid())


func test_collects_every_error_instead_of_stopping_at_the_first() -> void:
	var data := _assign(_assign(_raw(), "bullet.speed", -1.0), "tank.speed_forward", -2.0)
	var cfg := Config.from_dict(data)
	assert_gte(cfg.errors.size(), 2, "%s" % [cfg.errors])


func test_validation_does_not_modify_the_input() -> void:
	var data := _assign(_raw(), "bullet.speed", -1.0)
	var before := data.hash()
	Config.from_dict(data)
	assert_eq(data.hash(), before)
