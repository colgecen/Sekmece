extends TankTestBase
## S-TNK-5: tank - tank itişmesi ve sıkışma çözümü; kimse duvara ya da birbirine gömülmez.

## Bu derinliğe kadar bindirme temas sayılır.
const TOUCH := 1e-6

var _tanks: Array[TankState] = []


func _step(physics: TankPhysics, walls: MazeWalls, inputs: Array[InputFrame]) -> void:
	for i in _tanks.size():
		physics.move(_tanks[i], inputs[i], walls, DT)
	physics.resolve_tanks(_tanks, walls, DT)


## A'nın kenarlarından biri B'nin içine giriyor mu (B'nin yerel çerçevesinde kırpma).
func _hull_enters(a: TankState, b: TankState) -> bool:
	var hl := _config().get_float("tank.hull_length") / 2.0
	var hw := _config().get_float("tank.hull_width") / 2.0
	var xs: Array[float] = []
	var ys: Array[float] = []
	for corner: Array in [[1, 1], [-1, 1], [-1, -1], [1, -1]]:
		var wx: float = a.x + cos(a.angle) * hl * corner[0] - sin(a.angle) * hw * corner[1] - b.x
		var wy: float = a.y + sin(a.angle) * hl * corner[0] + cos(a.angle) * hw * corner[1] - b.y
		xs.append(wx * cos(b.angle) + wy * sin(b.angle))
		ys.append(wy * cos(b.angle) - wx * sin(b.angle))
	for i in 4:
		var j := (i + 1) % 4
		if _segment_enters(
			xs[i], ys[i], xs[j], ys[j], -hl + TOUCH, -hw + TOUCH, hl - TOUCH, hw - TOUCH
		):
			return true
	return false


func _tanks_overlap(a: TankState, b: TankState) -> bool:
	var same_spot := absf(a.x - b.x) < TOUCH and absf(a.y - b.y) < TOUCH
	return same_spot or _hull_enters(a, b) or _hull_enters(b, a)


func _inputs(thrusts: Array) -> Array[InputFrame]:
	var list: Array[InputFrame] = []
	for thrust: int in thrusts:
		list.append(_frame(thrust))
	return list


func test_head_on_tanks_stop_each_other_symmetrically() -> void:
	var walls := _box(Vector2i(8, 3))
	var physics := _physics()
	_tanks = [_tank(2.0, 1.5, 0.0), _tank(5.0, 1.5, PI)]
	var inputs := _inputs([1, 1])
	for tick in 240:
		_step(physics, walls, inputs)
		assert_lt(_tanks[0].x, _tanks[1].x, "birbirinin içinden geçemez")
		assert_false(_tanks_overlap(_tanks[0], _tanks[1]), "tick=%d" % tick)
	assert_almost_eq(3.5 - _tanks[0].x, _tanks[1].x - 3.5, 1e-9, "itme yarı yarıya")
	assert_almost_eq(_tanks[1].x - _tanks[0].x, _config().get_float("tank.hull_length"), 1e-6)
	assert_almost_eq(_tanks[0].vx, 0.0, 1e-6, "dayanınca durur")


func test_driving_into_a_resting_tank_pushes_it() -> void:
	var walls := _box(Vector2i(8, 3))
	var physics := _physics()
	_tanks = [_tank(2.0, 1.5, 0.0), _tank(3.0, 1.5, 0.0)]
	for tick in 240:
		_step(physics, walls, _inputs([1, 0]))
	assert_gt(_tanks[1].x, 3.5, "duran tank itilmeli")
	assert_false(_tanks_overlap(_tanks[0], _tanks[1]))


func test_tank_pinned_against_a_wall_is_not_pushed_into_it() -> void:
	var walls := _box(Vector2i(8, 3))
	var physics := _physics()
	var wall_x := _thickness() / 2.0 + _config().get_float("tank.hull_length") / 2.0
	_tanks = [_tank(wall_x, 1.5, 0.0), _tank(2.0, 1.5, PI)]
	for tick in 360:
		_step(physics, walls, _inputs([0, 1]))
		assert_false(_embedded(walls, _tanks[0]), "tick=%d duvara gömüldü" % tick)
		assert_false(_tanks_overlap(_tanks[0], _tanks[1]), "tick=%d" % tick)
	assert_almost_eq(_tanks[0].x, wall_x, 1e-6, "dayalı tank yerinde kalır")


func test_squeeze_from_both_ends_of_a_corridor() -> void:
	var walls := _box(Vector2i(6, 1))
	var physics := _physics()
	_tanks = [_tank(0.5, 0.5, 0.0), _tank(3.0, 0.5, PI / 2.0), _tank(5.5, 0.5, PI)]
	for tick in 600:
		_step(physics, walls, _inputs([1, 0, 1]))
		for i in 3:
			assert_false(_embedded(walls, _tanks[i]), "tick=%d tank %d" % [tick, i])
			for j in range(i + 1, 3):
				assert_false(_tanks_overlap(_tanks[i], _tanks[j]), "tick=%d %d-%d" % [tick, i, j])
		assert_lt(_tanks[0].x, _tanks[1].x)
		assert_lt(_tanks[1].x, _tanks[2].x)


func test_one_tank_can_push_a_chain_of_two() -> void:
	# Açık alanda itme zincir boyunca aktarılır; kimse donup kalmaz.
	var walls := _box(Vector2i(12, 3))
	var physics := _physics()
	_tanks = [_tank(2.0, 1.5, 0.0), _tank(2.5, 1.5, 0.0), _tank(3.0, 1.5, 0.0)]
	for tick in 240:
		_step(physics, walls, _inputs([1, 0, 0]))
		assert_false(_tanks_overlap(_tanks[0], _tanks[1]), "tick=%d 0-1" % tick)
		assert_false(_tanks_overlap(_tanks[1], _tanks[2]), "tick=%d 1-2" % tick)
	gut.p(
		(
			"zincir: son x = %.3f %.3f %.3f, geri alınan=%d"
			% [_tanks[0].x, _tanks[1].x, _tanks[2].x, physics.reverts]
		)
	)
	assert_gt(_tanks[2].x, 3.5, "en öndeki tank itilmeli")
	assert_eq(physics.reverts, 0, "serbest zincirde geri alma olmamalı")


func test_dead_tanks_do_not_block() -> void:
	var walls := _box(Vector2i(8, 3))
	var physics := _physics()
	_tanks = [_tank(2.0, 1.5, 0.0), _tank(3.0, 1.5, 0.0)]
	_tanks[1].alive = false
	for tick in 120:
		physics.move(_tanks[0], _frame(1), walls, DT)
		physics.resolve_tanks(_tanks, walls, DT)
	var forward := _config().get_float("tank.speed_forward")
	assert_almost_eq(_tanks[0].x, 2.0 + forward, 1e-9, "enkaz yolu kesmez")
	assert_eq(_tanks[1].x, 3.0)


func test_eight_tanks_in_a_small_maze_never_overlap_or_embed() -> void:
	var rng := Pcg32.new(55)
	var physics := _physics()
	var failures: Array[String] = []
	var contacts := 0
	for map_seed in 20:
		var walls := _map(Vector2i(6, 4), map_seed)
		_tanks = []
		for i in 8:
			_tanks.append(_tank(i % 4 + 1.0, floorf(i / 4.0) * 2.0 + 0.5, rng.next_float() * TAU))
			assert(physics.resolve_walls(_tanks[i], walls))
			_tanks[i].save_pose()
		var inputs := _inputs([1, 1, 1, 1, 1, 1, 1, 1])
		for tick in 1800:
			if tick % 40 == 0:
				for input in inputs:
					input.turn = rng.next_bounded(3) - 1
					input.thrust = [1, 1, 1, -1, 0][rng.next_bounded(5)]
			_step(physics, walls, inputs)
			if tick % 4 != 0:
				continue
			for i in 8:
				if _embedded(walls, _tanks[i]):
					failures.append("map=%d tick=%d tank %d duvarda" % [map_seed, tick, i])
				for j in range(i + 1, 8):
					var gap := (
						Vector2(_tanks[i].x - _tanks[j].x, _tanks[i].y - _tanks[j].y).length()
					)
					if gap < 0.5:
						contacts += 1
						if _tanks_overlap(_tanks[i], _tanks[j]):
							failures.append("map=%d tick=%d %d-%d bindi" % [map_seed, tick, i, j])
			if not failures.is_empty():
				break
		if not failures.is_empty():
			break
	gut.p("yakın temas örneği=%d, geri alınan=%d" % [contacts, physics.reverts])
	assert_eq(failures.size(), 0, "%s" % [failures.slice(0, 5)])
	assert_gt(contacts, 500, "tanklar gerçekten itişmeli")
