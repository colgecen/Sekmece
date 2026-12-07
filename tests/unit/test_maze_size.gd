extends MazeTestBase
## Boyut ön ayarları, özel boyut sınırları ve U-MAZE-5 (süre) ile tohumdan harita üretimi.


func _config() -> Config:
	return Config.load_default()


func test_presets_match_the_spec_table() -> void:
	var cfg := _config()
	assert_eq(MazeSize.from_preset(cfg, "small"), Vector2i(8, 5))
	assert_eq(MazeSize.from_preset(cfg, "medium"), Vector2i(12, 7))
	assert_eq(MazeSize.from_preset(cfg, "large"), Vector2i(18, 10))
	assert_eq(MazeSize.from_preset(cfg, "huge"), Vector2i(28, 16))


func test_unknown_preset_falls_back_to_default_size() -> void:
	assert_eq(MazeSize.from_preset(_config(), "nope"), Vector2i(12, 7))


func test_custom_size_limits_are_inclusive() -> void:
	var cfg := _config()
	assert_true(MazeSize.is_allowed(cfg, Vector2i(6, 4)))
	assert_true(MazeSize.is_allowed(cfg, Vector2i(40, 22)))
	for size: Vector2i in [Vector2i(5, 4), Vector2i(6, 3), Vector2i(41, 22), Vector2i(40, 23)]:
		assert_false(MazeSize.is_allowed(cfg, size), "%s" % size)


func test_clamp_pulls_each_axis_into_range() -> void:
	var cfg := _config()
	assert_eq(MazeSize.clamp_size(cfg, Vector2i(1, 100)), Vector2i(6, 22))
	assert_eq(MazeSize.clamp_size(cfg, Vector2i(20, 10)), Vector2i(20, 10))


func test_smallest_and_largest_maps_build_under_50_ms() -> void:
	var cfg := _config()
	var ratio := cfg.get_float_pair("grid.wall_removal_ratio")
	var thickness := cfg.get_float("grid.wall_thickness")
	for key in ["grid.min_size", "grid.max_size"]:
		var size := cfg.get_int_pair(key)
		var start := Time.get_ticks_usec()
		var maze := Maze.from_seed(size, 12345, ratio)
		MazeWalls.build(maze, thickness)
		var ms := (Time.get_ticks_usec() - start) / 1000.0
		gut.p("%s: %.2f ms" % [size, ms])
		assert_lt(ms, 50.0, "%s" % size)
		assert_eq(_reachable_cells(maze), size.x * size.y)


func test_same_seed_code_and_size_give_the_same_map() -> void:
	var ratio := _config().get_float_pair("grid.wall_removal_ratio")
	var seed_value := SeedCode.decode("7K3M9QX2")
	var a := Maze.from_seed(Vector2i(12, 7), seed_value, ratio)
	var b := Maze.from_seed(Vector2i(12, 7), seed_value, ratio)
	assert_eq(a.to_bytes(), b.to_bytes())
	var other := Maze.from_seed(Vector2i(12, 7), seed_value + 1, ratio)
	assert_ne(a.to_bytes(), other.to_bytes())


func test_from_seed_applies_wall_removal() -> void:
	var ratio := _config().get_float_pair("grid.wall_removal_ratio")
	var maze := Maze.from_seed(Vector2i(12, 7), 1, ratio)
	assert_gt(_open_interior_walls(maze), 12 * 7 - 1)
