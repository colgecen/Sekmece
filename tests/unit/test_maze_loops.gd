extends MazeTestBase
## U-MAZE-2 (silme oranı) ve U-MAZE-4 (dış çerçeve): döngü açmak için iç duvar silme.

const SEEDS_PER_SIZE := 500


func _ratio() -> PackedFloat64Array:
	return Config.load_default().get_float_pair("grid.wall_removal_ratio")


func _all_sizes() -> Array[Vector2i]:
	var cfg := Config.load_default()
	var sizes: Array[Vector2i] = [
		cfg.get_int_pair("grid.min_size"), cfg.get_int_pair("grid.max_size")
	]
	for preset in ["small", "medium", "large", "huge"]:
		sizes.append(_preset_size(preset))
	return sizes


func _present_interior_walls(maze: Maze) -> int:
	var slots := (maze.width - 1) * maze.height + maze.width * (maze.height - 1)
	return slots - _open_interior_walls(maze)


func test_removal_keeps_ratio_connectivity_and_border() -> void:
	var ratio := _ratio()
	for size in _all_sizes():
		# 40x22 pahalıdır; sınır boyutlarında daha az tohum yeter.
		var seeds := SEEDS_PER_SIZE if size.x * size.y <= 448 else 50
		var failures: Array[String] = []
		for seed_value in seeds:
			var rng := Pcg32.new(seed_value)
			var maze := Maze.generate(size.x, size.y, rng)
			var before := _present_interior_walls(maze)
			var removed := maze.remove_interior_walls(ratio[0], ratio[1], rng)
			var share := float(before - _present_interior_walls(maze)) / before
			if removed != before - _present_interior_walls(maze):
				failures.append("seed=%d dönen sayı yanlış" % seed_value)
			elif share < ratio[0] - 1e-9 or share > ratio[1] + 1e-9:
				failures.append("seed=%d oran=%f" % [seed_value, share])
			elif _reachable_cells(maze) != size.x * size.y:
				failures.append("seed=%d bağlantı koptu" % seed_value)
			elif not _has_full_border(maze):
				failures.append("seed=%d çerçeve eksik" % seed_value)
		assert_eq(failures, [], "%s: %s" % [size, failures.slice(0, 5)])


func test_removal_count_covers_the_whole_integer_range() -> void:
	# 6x4: üretim sonrası (6-1)*(4-1) = 15 iç duvar; %20..%30 → 3 ya da 4 duvar.
	# 0.2 * 15 float'ta 3.0000000000000004'tür: alt sınır 3 yine de seçilebilmeli.
	var seen := {}
	for seed_value in 200:
		var rng := Pcg32.new(seed_value)
		var maze := Maze.generate(6, 4, rng)
		seen[maze.remove_interior_walls(0.2, 0.3, rng)] = true
	var counts := seen.keys()
	counts.sort()
	assert_eq(counts, [3, 4])


func test_removal_creates_loops() -> void:
	var rng := Pcg32.new(1)
	var maze := Maze.generate(12, 7, rng)
	maze.remove_interior_walls(0.2, 0.3, rng)
	assert_gt(_open_interior_walls(maze), 12 * 7 - 1, "kapsayan ağaçtan fazla açıklık = döngü")


func test_removal_is_deterministic() -> void:
	for seed_value in 50:
		var results: Array[PackedByteArray] = []
		for run in 2:
			var rng := Pcg32.new(seed_value)
			var maze := Maze.generate(18, 10, rng)
			maze.remove_interior_walls(0.2, 0.3, rng)
			results.append(maze.to_bytes())
		assert_eq(results[0], results[1], "seed=%d" % seed_value)


func test_removal_on_corridor_without_interior_walls_does_nothing() -> void:
	var rng := Pcg32.new(1)
	var maze := Maze.generate(1, 9, rng)
	var before := maze.to_bytes()
	assert_eq(maze.remove_interior_walls(0.2, 0.3, rng), 0)
	assert_eq(maze.to_bytes(), before)
