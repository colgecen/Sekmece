extends MazeTestBase
## U-MAZE-1 (bağlantı) ve U-MAZE-3 (determinizm) ile yinelemeli backtracker'ın değişmezleri.

const SEEDS_PER_SIZE := 500
const PRESETS: Array[String] = ["small", "medium", "large", "huge"]


func test_every_maze_is_connected_for_500_seeds_and_4_sizes() -> void:
	for preset in PRESETS:
		var size := _preset_size(preset)
		var failures: Array[String] = []
		for seed_value in SEEDS_PER_SIZE:
			var maze := _make(size.x, size.y, seed_value)
			var cells := size.x * size.y
			# Bağlantılı + tam (hücre - 1) açık iç duvar = döngüsüz kapsayan ağaç.
			if _reachable_cells(maze) != cells or _open_interior_walls(maze) != cells - 1:
				failures.append("%s seed=%d" % [preset, seed_value])
			elif not _has_full_border(maze):
				failures.append("%s seed=%d (çerçeve)" % [preset, seed_value])
		assert_eq(failures, [], "%s: %s" % [preset, failures.slice(0, 5)])


func test_same_seed_and_size_gives_identical_bytes() -> void:
	for seed_value in 50:
		var a := _make(12, 7, seed_value)
		var b := _make(12, 7, seed_value)
		assert_eq(a.to_bytes(), b.to_bytes(), "seed=%d" % seed_value)


func test_different_seeds_give_different_mazes() -> void:
	var unique := {}
	for seed_value in 100:
		unique[_make(12, 7, seed_value).to_bytes()] = true
	assert_eq(unique.size(), 100)


func test_different_sizes_give_different_bytes() -> void:
	# Boyut bayt dizisine dahildir: 8x5 ile 5x8 aynı sayıda duvara sahip olsa da ayrışır.
	assert_ne(_make(8, 5, 1).to_bytes(), _make(5, 8, 1).to_bytes())


func test_degenerate_sizes_are_generated() -> void:
	for size: Vector2i in [Vector2i(1, 1), Vector2i(1, 9), Vector2i(9, 1)]:
		var maze := _make(size.x, size.y, 3)
		assert_eq(_reachable_cells(maze), size.x * size.y, "%s" % size)
		assert_true(_has_full_border(maze), "%s" % size)


func test_deep_maze_does_not_overflow_the_stack() -> void:
	# 1x5000 koridor: DFS derinliği 5000, özyinelemeli bir üretici burada taşardı.
	var maze := _make(1, 5000, 1)
	assert_eq(_reachable_cells(maze), 5000)
