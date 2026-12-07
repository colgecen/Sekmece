extends TankTestBase
## İnceleme bulgusu: doğuş yeri labirent üretiminin başlangıç hücresine bağlı olmamalı.


func test_first_spawn_is_independent_of_the_maze_start_cell() -> void:
	var same := 0
	var seeds := 500
	for seed_value in seeds:
		# Maze.generate'in ilk çekilişi: başlangıç hücresi.
		var maze_start := Pcg32.new(seed_value).next_bounded(12 * 7)
		var sim := Simulation.new(_config(), _box(Vector2i(12, 7)), seed_value)
		Spawner.place_tanks(sim, 2, _config())
		var cell := floori(sim.tanks[0].y) * 12 + floori(sim.tanks[0].x)
		if cell == maze_start:
			same += 1
	gut.p("başlangıç hücresinde doğuş: %d / %d (şans ~%d)" % [same, seeds, seeds / 84])
	assert_lt(same, 25)
