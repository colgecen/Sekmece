extends MazeTestBase
## U-WALL-1: birleştirilmiş dikdörtgenler duvar kümesini birebir kapsar; hücre tablosu doğrudur.
##
## Alan eşitliği sıkıştırılmış ızgarada sınanır: tüm kenarlar k - T/2 ya da k + T/2 üzerindedir,
## bu yüzden k - T/2 çizgisine 2k, k + T/2 çizgisine 2k + 1 indeksi verilir.

const SIZES: Array[Vector2i] = [Vector2i(6, 4), Vector2i(12, 7), Vector2i(28, 16)]


func _thickness() -> float:
	return Config.load_default().get_float("grid.wall_thickness")


func _maze(size: Vector2i, seed_value: int) -> Maze:
	var rng := Pcg32.new(seed_value)
	var maze := Maze.generate(size.x, size.y, rng)
	var ratio := Config.load_default().get_float_pair("grid.wall_removal_ratio")
	maze.remove_interior_walls(ratio[0], ratio[1], rng)
	return maze


func _line_index(v: float) -> int:
	var k := roundi(v)
	return 2 * k + (1 if v > k else 0)


func _mark(map: Dictionary, x0: float, y0: float, x1: float, y1: float) -> void:
	for i in range(_line_index(x0), _line_index(x1)):
		for j in range(_line_index(y0), _line_index(y1)):
			map[Vector2i(i, j)] = true


## Her duvar parçası ayrı ayrı (kare uçlu, birim boy) boyanır: beklenen alan.
func _expected_cover(maze: Maze, t: float) -> Dictionary:
	var map := {}
	var h := t / 2.0
	for y in maze.height:
		for x in maze.width + 1:
			if maze.has_vertical_wall(x, y):
				_mark(map, x - h, y - h, x + h, y + 1 + h)
	for y in maze.height + 1:
		for x in maze.width:
			if maze.has_horizontal_wall(x, y):
				_mark(map, x - h, y - h, x + 1 + h, y + h)
	return map


func _actual_cover(walls: MazeWalls) -> Dictionary:
	var map := {}
	for i in walls.count:
		_mark(map, walls.min_x[i], walls.min_y[i], walls.max_x[i], walls.max_y[i])
	return map


func test_merged_rects_cover_exactly_the_wall_segments() -> void:
	var t := _thickness()
	for size in SIZES:
		for seed_value in 20:
			var maze := _maze(size, seed_value)
			var walls := MazeWalls.build(maze, t)
			var expected := _expected_cover(maze, t)
			var actual := _actual_cover(walls)
			var same := expected.size() == actual.size() and expected.has_all(actual.keys())
			assert_true(same, "%s seed=%d" % [size, seed_value])


func test_rects_have_wall_thickness_on_one_side() -> void:
	var t := _thickness()
	var walls := MazeWalls.build(_maze(Vector2i(12, 7), 4), t)
	for i in walls.count:
		var w := walls.max_x[i] - walls.min_x[i]
		var h := walls.max_y[i] - walls.min_y[i]
		assert_almost_eq(minf(w, h), t, 1e-12, "duvar %d" % i)
		assert_gt(maxf(w, h), 1.0, "duvar %d en az bir hücre boyunda" % i)


func test_collinear_neighbours_are_merged() -> void:
	# Aynı çizgideki iki dikdörtgen değiyorsa ya da örtüşüyorsa birleştirilmemiş demektir.
	var walls := MazeWalls.build(_maze(Vector2i(18, 10), 11), _thickness())
	var unmerged: Array[String] = []
	for i in walls.count:
		for j in range(i + 1, walls.count):
			var i_vertical := walls.max_y[i] - walls.min_y[i] > walls.max_x[i] - walls.min_x[i]
			var j_vertical := walls.max_y[j] - walls.min_y[j] > walls.max_x[j] - walls.min_x[j]
			if i_vertical != j_vertical:
				continue
			var same_line := (
				walls.min_x[i] == walls.min_x[j] if i_vertical else walls.min_y[i] == walls.min_y[j]
			)
			var touching := (
				walls.min_y[i] <= walls.max_y[j] and walls.min_y[j] <= walls.max_y[i]
				if i_vertical
				else walls.min_x[i] <= walls.max_x[j] and walls.min_x[j] <= walls.max_x[i]
			)
			if same_line and touching:
				unmerged.append("%d-%d" % [i, j])
	assert_eq(unmerged, [])


func test_full_grid_merges_each_line_into_one_rect() -> void:
	# Hiç açıklık yokken her çizgi tek dikdörtgen: (5 + 1) dikey + (3 + 1) yatay.
	var walls := MazeWalls.build(Maze.new(5, 3), 0.1)
	assert_eq(walls.count, 10)


func test_coordinates_keep_64_bit_precision() -> void:
	var walls := MazeWalls.build(Maze.new(5, 3), 0.07)
	assert_eq(walls.min_x[0], 0.0 - 0.07 / 2.0, "float32'ye düşmemeli")


func test_cell_table_matches_brute_force_overlap() -> void:
	for size in SIZES:
		var walls := MazeWalls.build(_maze(size, 7), _thickness())
		var wrong: Array[String] = []
		for y in size.y:
			for x in size.x:
				var expected: Array[int] = []
				for i in walls.count:
					var overlaps_x := walls.min_x[i] < x + 1 and walls.max_x[i] > x
					if overlaps_x and walls.min_y[i] < y + 1 and walls.max_y[i] > y:
						expected.append(i)
				var actual := Array(walls.walls_in_cell(x, y))
				actual.sort()
				if actual != Array(expected):
					wrong.append("(%d,%d)" % [x, y])
		assert_eq(wrong, [], "%s" % size)
