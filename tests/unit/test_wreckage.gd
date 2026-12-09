extends GutTest
## T-090: parçalanma, yanık izi, duman ve palet izleri (TANKS §5-6).


func _config() -> Config:
	return Config.load_default()


func _walls(size: Vector2i = Vector2i(8, 5), seed_value: int = 1) -> MazeWalls:
	var maze := Maze.from_seed(size, seed_value, PackedFloat64Array([0.2, 0.3]))
	return MazeWalls.build(maze, 0.07)


func _sim(tanks: int = 2) -> Simulation:
	var sim := Simulation.new(_config(), _walls(), 1)
	sim.pickups.kinds = PackedInt32Array()
	Spawner.place_tanks(sim, tanks, _config())
	return sim


func _board(sim: Simulation) -> BoardView:
	var board: BoardView = add_child_autofree(BoardView.new())
	board.setup_round(sim, _config())
	return board


func _kill(sim: Simulation, board: BoardView, victim: int) -> void:
	sim.events.clear()
	sim.kill(victim, 1 - victim, sim.tanks[victim].x, sim.tanks[victim].y)
	board.on_events(sim)


func test_a_death_breaks_the_tank_into_six_pieces_and_leaves_a_scorch() -> void:
	var sim := _sim()
	var board := _board(sim)
	_kill(sim, board, 0)
	assert_eq(board.wreckage.piece_count(), 6)
	assert_eq(board.wreckage.scorch_count(), 1)
	assert_gt(board.wreckage.smoke_count(), 3)
	_kill(sim, board, 1)
	assert_eq(board.wreckage.piece_count(), 12)


func test_pieces_fade_out_in_two_and_a_half_seconds_but_the_scorch_stays() -> void:
	var sim := _sim()
	var board := _board(sim)
	_kill(sim, board, 0)
	for frame in 144:
		board.refresh(sim, 1.0, 1.0 / 60.0)
	assert_eq(board.wreckage.piece_count(), 6, "2.4 sn")
	for frame in 12:
		board.refresh(sim, 1.0, 1.0 / 60.0)
	assert_eq(board.wreckage.piece_count(), 0)
	assert_eq(board.wreckage.smoke_count(), 0, "duman 1.5 sn")
	assert_eq(board.wreckage.scorch_count(), 1)
	board.setup_round(sim, _config())
	assert_eq(board.wreckage.scorch_count(), 0, "yeni turda temiz zemin")


func test_pieces_bounce_off_walls_and_never_leave_the_map() -> void:
	var walls := _walls(Vector2i(6, 4), 3)
	var wreck: Wreckage = add_child_autofree(Wreckage.new())
	wreck.setup_round(walls, _config())
	var rng := Pcg32.new(90)
	var inside := 0
	var moved := 0.0
	for trial in 60:
		wreck.clear()
		var cell := Vector2(rng.next_bounded(6) + 0.5, rng.next_bounded(4) + 0.5)
		wreck.explode(cell.x, cell.y, rng.next_float() * TAU, Color.RED, Vector2.RIGHT)
		for frame in 60:
			wreck.refresh(1.0 / 30.0)
			for i in wreck.piece_count():
				var at := wreck.piece_position(i)
				for w in walls.count:
					var dx := maxf(maxf(walls.min_x[w] - at.x, at.x - walls.max_x[w]), 0.0)
					var dy := maxf(maxf(walls.min_y[w] - at.y, at.y - walls.max_y[w]), 0.0)
					if Vector2(dx, dy).length() < 0.02:
						inside += 1
				moved = maxf(moved, at.distance_to(cell))
	assert_eq(inside, 0)
	assert_gt(moved, 0.4)


func test_pieces_fly_mostly_away_from_the_shot() -> void:
	var wreck: Wreckage = add_child_autofree(Wreckage.new())
	wreck.setup_round(_walls(), _config())
	var forward := 0
	var total := 0
	for trial in 40:
		wreck.clear()
		wreck.explode(4.5, 2.5, 0.0, Color.RED, Vector2.DOWN)
		for i in wreck.piece_count():
			total += 1
			if wreck.piece_velocity(i).y > 0.0:
				forward += 1
			assert_between(wreck.piece_velocity(i).length(), 0.5, 2.0)
	assert_gt(float(forward) / total, 0.75)


func test_the_shot_direction_comes_from_the_hit_point() -> void:
	var sim := _sim()
	var board := _board(sim)
	var tank := sim.tanks[0]
	sim.events.clear()
	sim.events.push(EventQueue.Type.DEATH, tank.x - 0.2, tank.y, 0, 1)
	tank.alive = false
	board.on_events(sim)
	var forward := 0
	for i in 6:
		if board.wreckage.piece_velocity(i).x > 0.0:
			forward += 1
	assert_gte(forward, 4, "soldan vurulan tank sağa saçılır")


func test_effects_never_touch_the_simulation() -> void:
	var hashes: Array[int] = []
	for with_views: bool in [false, true]:
		var sim := _sim(4)
		var board: BoardView = _board(sim) if with_views else null
		var frames: Array[InputFrame] = []
		for i in 4:
			var frame := InputFrame.new()
			frame.thrust = 1
			frame.turn = i % 3 - 1
			frames.append(frame)
		for tick in 900:
			for frame in frames:
				frame.fire_pressed = tick % 40 == 0
			sim.step(frames)
			if board != null:
				board.on_events(sim)
				board.refresh(sim, 0.5, 1.0 / 120.0)
		hashes.append(sim.state_hash())
	assert_eq(hashes[0], hashes[1])


func _drive(sim: Simulation, board: BoardView, seconds: float, thrust: int) -> void:
	var frames: Array[InputFrame] = [InputFrame.new(), InputFrame.new()]
	frames[0].thrust = thrust
	frames[0].turn = thrust
	for tick in roundi(seconds * 120):
		sim.step(frames)
		if tick % 2 == 1:
			board.refresh(sim, 1.0, 1.0 / 60.0)


func test_moving_leaves_two_fading_tracks_that_vanish_after_three_seconds() -> void:
	var sim := _sim()
	var board := _board(sim)
	_drive(sim, board, 1.0, 1)
	assert_gt(board.tracks.point_count(0), 8)
	assert_eq(board.tracks.point_count(1), 0, "duran tank iz bırakmaz")
	var line := board.tracks.line(0, 0)
	assert_almost_eq(line.width, 0.015, 1e-6)
	var newest := line.gradient.get_color(line.gradient.get_point_count() - 1).a
	var oldest := line.gradient.get_color(0).a
	assert_almost_eq(newest, 0.18, 0.02)
	assert_lt(oldest, newest, "eski uç daha soluk")
	_drive(sim, board, 3.2, 0)
	assert_eq(board.tracks.point_count(0), 0)


func test_tracks_are_bounded_and_can_be_switched_off() -> void:
	var sim := _sim()
	var board := _board(sim)
	var most := 0
	for lap in 8:
		_drive(sim, board, 1.0, 1)
		most = maxi(most, board.tracks.point_count(0))
	assert_lte(most, _config().get_int("effects.track_max_points"))
	board.tracks.enabled = false
	board.refresh(sim, 1.0, 0.0)
	assert_eq(board.tracks.point_count(0), 0)
	_drive(sim, board, 1.0, 1)
	assert_eq(board.tracks.point_count(0), 0)


func test_wreckage_layers_under_and_over_the_tanks() -> void:
	var sim := _sim()
	var board := _board(sim)
	var tank_at := board.tank_views[0].get_index()
	assert_lt(board.tracks.get_index(), tank_at)
	assert_lt(board.wreckage.ground.get_index(), tank_at, "yanık izi yerde")
	assert_gt(board.wreckage.get_index(), tank_at, "parçalar üstte")


## Yön modunda gövde bir anda döner: izler tankın içinden çapraz geçmemeli.
func test_instant_turns_do_not_cross_or_jump_the_tracks() -> void:
	var view: TrackView = add_child_autofree(TrackView.new())
	view.setup_round(1, _config())
	var sim := Simulation.new(_config(), _walls(), 1)
	sim.add_tank(1.0, 1.0, 0.0)
	var tank := sim.tanks[0]
	for frame in 40:
		tank.x += 0.025
		view.refresh(sim, 1.0 / 60.0)
	# 180 derece: sola doğru geri döner.
	tank.angle = PI
	for frame in 20:
		tank.x -= 0.025
		view.refresh(sim, 1.0 / 60.0)
	var left := view.line(0, 0).points
	var right := view.line(0, 1).points
	for i in left.size():
		assert_almost_eq(absf(left[i].y - 1.0), 0.105, 1e-3)
		assert_true((left[i].y - 1.0) * (left[0].y - 1.0) > 0.0, "sol iz taraf değiştirmez")
	# 90 derece: güneye. Köşe yumuşak olmalı, iki nokta arası sıçrama olmamalı.
	tank.angle = PI / 2.0
	for frame in 40:
		tank.y += 0.025
		view.refresh(sim, 1.0 / 60.0)
	var longest := 0.0
	for line: PackedVector2Array in [view.line(0, 0).points, view.line(0, 1).points]:
		for i in range(1, line.size()):
			longest = maxf(longest, line[i].distance_to(line[i - 1]))
	assert_lt(longest, 0.12)
	assert_gt(right.size(), 10)
