extends MazeTestBase
## T-070: BFS akış alanı (botlar, güdümlü füze, sağ tıkla git).


func _step_is_open(maze: Maze, from: Vector2i, to: Vector2i) -> bool:
	var delta := to - from
	if absi(delta.x) + absi(delta.y) != 1:
		return false
	if delta.x != 0:
		return not maze.has_vertical_wall(maxi(from.x, to.x), from.y)
	return not maze.has_horizontal_wall(from.x, maxi(from.y, to.y))


func test_every_cell_reaches_the_goal_on_two_hundred_maps() -> void:
	var cfg := Config.load_default()
	var ratio := cfg.get_float_pair("grid.wall_removal_ratio")
	var sizes: Array[Vector2i] = [
		Vector2i(6, 4), Vector2i(12, 7), Vector2i(18, 10), Vector2i(40, 22)
	]
	var rng := Pcg32.new(70)
	var field := FlowField.new()
	var failures: Array[String] = []
	for map_seed in 200:
		var size := sizes[map_seed % sizes.size()]
		var maze := Maze.from_seed(size, map_seed, ratio)
		var goal := Vector2i(rng.next_bounded(size.x), rng.next_bounded(size.y))
		# Aynı nesne farklı boyutlarda yeniden kullanılır.
		field.build(maze, goal)
		for y in size.y:
			for x in size.x:
				var cell := Vector2i(x, y)
				var left := field.distance(cell)
				while left > 0:
					var next := field.next_cell(cell)
					if not _step_is_open(maze, cell, next) or field.distance(next) != left - 1:
						break
					cell = next
					left -= 1
				if cell != goal or left != 0:
					failures.append("harita=%d hücre=%d,%d" % [map_seed, x, y])
	assert_eq(failures, [], "%s" % [failures.slice(0, 5)])


func test_rebuilding_reuses_the_buffers() -> void:
	var maze := Maze.from_seed(Vector2i(40, 22), 1, PackedFloat64Array([0.2, 0.3]))
	var field := FlowField.new()
	field.build(maze, Vector2i.ZERO)
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory := Performance.get_monitor(Performance.MEMORY_STATIC)
	for i in 200:
		field.build(maze, Vector2i(i % 40, i % 22))
	assert_eq(Performance.get_monitor(Performance.OBJECT_COUNT), objects)
	assert_lt(Performance.get_monitor(Performance.MEMORY_STATIC) - memory, 4096.0)


func test_changing_a_wall_changes_the_path() -> void:
	var maze := Maze.new(3, 1)
	maze.set_vertical_wall(1, 0, false)
	var field := FlowField.new()
	field.build(maze, Vector2i(2, 0))
	assert_eq(field.distance(Vector2i.ZERO), -1)
	maze.set_vertical_wall(2, 0, false)
	field.build(maze, Vector2i(2, 0))
	assert_eq(field.distance(Vector2i.ZERO), 2, "komşuluk önbelleği tazelenir")
