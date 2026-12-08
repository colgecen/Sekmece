extends GutTest
## P-VIEW-1: 8 tank, mermi, parça ve izlerin görünüm güncellemesi (bütçe 1 ms).
## Aşım testi düşürmez, "UYARI" yazar.

const FRAMES := 600


func test_p_view_1_eight_tanks() -> void:
	var config := Config.load_default()
	var maze := Maze.from_seed(Vector2i(12, 7), 1, config.get_float_pair("grid.wall_removal_ratio"))
	var sim := Simulation.new(config, MazeWalls.build(maze, 0.07), 1)
	var inputs: Array[InputFrame] = []
	for i in 8:
		sim.add_tank(i % 4 * 3 + 1.5, floorf(i / 4.0) * 4.0 + 1.5, i * 0.7)
		var input := InputFrame.new()
		input.thrust = 1
		input.turn = 1
		inputs.append(input)
	var board := BoardView.new()
	add_child_autofree(board)
	board.setup_round(sim, config)
	var total := 0
	var worst := 0
	for frame in FRAMES:
		for input in inputs:
			input.fire_pressed = frame % 20 == 0
		sim.step(inputs)
		# Sürekli parçalanma da ölçüme girsin: her yarım saniyede bir tank "ölür".
		if frame % 30 == 0:
			sim.kill(frame / 30 % 8, -1, sim.tanks[frame / 30 % 8].x, sim.tanks[frame / 30 % 8].y)
		var start := Time.get_ticks_usec()
		board.on_events(sim)
		board.refresh(sim, 0.5, 1.0 / 60.0)
		var elapsed := Time.get_ticks_usec() - start
		total += elapsed
		worst = maxi(worst, elapsed)
		for tank in sim.tanks:
			tank.alive = true
		await get_tree().process_frame
	var average := total / 1000.0 / FRAMES
	var verdict := "" if average <= 1.0 else "UYARI bütçe aşıldı: "
	gut.p(
		(
			"%sP-VIEW-1 ort=%.3f ms en kötü=%.3f ms mermi=%d"
			% [verdict, average, worst / 1000.0, sim.bullets.count]
		)
	)
	assert_gt(total, 0)
