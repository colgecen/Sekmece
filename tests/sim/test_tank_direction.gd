extends TankTestBase
## S-TNK-4: yön modunda anında dönüş. Sızma ve karşıya geçme yok; itme sınırlı.

## Duvara yaslı anında dönüşte izin verilen en büyük itme (TESTING S-TNK-4).
## Anında dönüşte gövdenin en çok itildiği yol. Hız arttıkça tick başı ilerleme büyür.
const MAX_PUSH := 0.115
const EIGHT: Array = [[1, 0], [1, 1], [0, 1], [-1, 1], [-1, 0], [-1, -1], [0, -1], [1, -1]]


func _move_frame(x: int, y: int) -> InputFrame:
	var input := InputFrame.new()
	input.move_x = x
	input.move_y = y
	return input


## Niyet edilen konumdan sapma: duvar çözümünün tankı ne kadar ittiği.
func _push(tank: TankState, speed: float) -> float:
	var dx := tank.x - (tank.prev_x + cos(tank.angle) * speed * DT)
	var dy := tank.y - (tank.prev_y + sin(tank.angle) * speed * DT)
	return sqrt(dx * dx + dy * dy)


func test_centred_tank_turns_through_eight_directions_without_any_push() -> void:
	var walls := _box(Vector2i(8, 1))
	var physics := _physics()
	var tank := _tank(4.0, 0.5, 0.0)
	var worst := 0.0
	for round_index in 4:
		for direction: Array in EIGHT:
			physics.move(tank, _move_frame(direction[0], direction[1]), walls, DT)
			worst = maxf(worst, _push(tank, physics.speed_forward))
			assert_false(_embedded(walls, tank))
	assert_almost_eq(worst, 0.0, 1e-9, "ortada dönerken duvara değmez")
	assert_eq(physics.reverts, 0)


func test_turning_while_pressed_against_each_wall_stays_inside() -> void:
	var walls := _box(Vector2i(8, 1))
	var physics := _physics()
	var worst := 0.0
	var half := _thickness() / 2.0
	# Yan yana yaslı (merkez, duvar yüzünden yarı genişlik uzakta), sonra 8 yöne dönüş.
	for side: int in [-1, 1]:
		var y := 0.5 + side * (0.5 - half - physics.half_width)
		for direction: Array in EIGHT:
			var tank := _tank(4.0, y, 0.0)
			physics.move(tank, _move_frame(direction[0], direction[1]), walls, DT)
			worst = maxf(worst, _push(tank, physics.speed_forward))
			assert_false(_embedded(walls, tank), "%s yan=%d" % [direction, side])
			assert_between(tank.y, half, 1.0 - half, "koridordan çıkmaz")
	gut.p("yaslıyken en büyük itme: %.4f c" % worst)
	assert_between(worst, 0.06, MAX_PUSH)
	assert_eq(physics.reverts, 0)


func test_random_direction_driving_never_embeds_or_crosses() -> void:
	var rng := Pcg32.new(4)
	var physics := _physics()
	var failures: Array[String] = []
	var worst := 0.0
	var ratio := _config().get_float_pair("grid.wall_removal_ratio")
	for map_seed in 100:
		var maze := Maze.from_seed(Vector2i(12, 7), map_seed, ratio)
		var walls := MazeWalls.build(maze, _thickness())
		var tank := _tank(rng.next_bounded(12) + 0.5, rng.next_bounded(7) + 0.5, 0.0)
		var input := _move_frame(1, 0)
		for tick in 2400:
			if tick % 20 == 0:
				input.move_x = rng.next_bounded(3) - 1
				input.move_y = rng.next_bounded(3) - 1
			var before := tank.angle
			physics.move(tank, input, walls, DT)
			if absf(angle_difference(before, tank.angle)) > 0.1:
				worst = maxf(worst, _push(tank, physics.speed_forward))
			# Tek tick'te bir duvar kalınlığından çok yer değiştirme karşıya geçme demektir.
			if absf(tank.x - tank.prev_x) > 0.13 or absf(tank.y - tank.prev_y) > 0.13:
				failures.append("map=%d tick=%d sıçradı" % [map_seed, tick])
				break
			if _embedded(walls, tank):
				failures.append("map=%d tick=%d gömüldü" % [map_seed, tick])
				break
	gut.p(
		"rastgele sürüşte en büyük dönüş itmesi: %.4f c, geri alınan=%d" % [worst, physics.reverts]
	)
	assert_eq(failures.size(), 0, "%s" % [failures.slice(0, 5)])
	assert_lt(worst, MAX_PUSH)
