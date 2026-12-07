extends GutTest
## P-TICK-1/2, P-MAZE-1, P-BOT-1: tick, harita ve bot süreleri. Sonuç tests/perf/results.json.
## Bütçe aşımı testi düşürmez, "UYARI" yazar (godot-testing); T-027 / T-101 için engeldir.

const RESULTS_PATH := "res://tests/perf/results.json"
const WARMUP := 200
const MEASURED := 2000
const SIZE := Vector2i(12, 7)

static var _results: Dictionary = {}


func _config() -> Config:
	return Config.load_default()


func _map(seed_value: int, size: Vector2i) -> MazeWalls:
	var cfg := _config()
	var maze := Maze.from_seed(size, seed_value, cfg.get_float_pair("grid.wall_removal_ratio"))
	return MazeWalls.build(maze, cfg.get_float("grid.wall_thickness"))


## Havadaki mermi sayısını hedefe tamamlar (ölçüm dışında çağrılır).
func _top_up(sim: Simulation, target: int, rng: Pcg32) -> void:
	var speed := sim.gun.bullet_speed
	while sim.bullets.count < target:
		var angle := rng.next_float() * TAU
		sim.bullets.spawn(
			rng.next_bounded(SIZE.x) + 0.5,
			rng.next_bounded(SIZE.y) + 0.5,
			cos(angle) * speed,
			sin(angle) * speed,
			rng.next_bounded(sim.tanks.size())
		)


func _measure(tank_count: int, bullet_count: int) -> Dictionary:
	var sim := Simulation.new(_config(), _map(1, SIZE), 1)
	var inputs: Array[InputFrame] = []
	for i in tank_count:
		sim.add_tank(i % 4 * 3 + 1.5, floorf(i / 4.0) * 4.0 + 1.5, i * 0.7)
		inputs.append(InputFrame.new())
	var rng := Pcg32.new(99)
	var samples := PackedInt64Array()
	var bullets := 0
	for tick in WARMUP + MEASURED:
		for i in tank_count:
			if (tick + i * 11) % 45 == 0:
				inputs[i].turn = rng.next_bounded(3) - 1
				inputs[i].thrust = [1, 1, 1, -1][rng.next_bounded(4)]
			inputs[i].fire_pressed = rng.next_bounded(60) == 0
		for tank in sim.tanks:
			tank.alive = true
		_top_up(sim, bullet_count, rng)
		var in_flight := sim.bullets.count
		var start := Time.get_ticks_usec()
		sim.step(inputs)
		var elapsed := Time.get_ticks_usec() - start
		if tick >= WARMUP:
			samples.append(elapsed)
			bullets += in_flight
	samples.sort()
	var total := 0
	for sample in samples:
		total += sample
	return {
		"avg_ms": total / 1000.0 / samples.size(),
		"p99_ms": samples[int(samples.size() * 0.99)] / 1000.0,
		"max_ms": samples[samples.size() - 1] / 1000.0,
		"avg_bullets": float(bullets) / samples.size(),
		"tanks": tank_count,
		"diag": sim.bullets.diag,
	}


func _report(id: String, result: Dictionary, budgets: Dictionary) -> void:
	var within := true
	for key: String in budgets:
		result["budget_" + key] = budgets[key]
		if result[key] > budgets[key]:
			within = false
	result["within_budget"] = within
	_results[id] = result
	gut.p("%s%s %s" % ["" if within else "UYARI bütçe aşıldı: ", id, JSON.stringify(result)])


func test_p_tick_1_eight_tanks_and_two_hundred_bullets() -> void:
	var result := _measure(8, 200)
	_report("P-TICK-1", result, {"avg_ms": 1.5, "p99_ms": 3.0})
	assert_gt(result.avg_bullets, 199.0, "ölçüm 200 mermiyle yapılmalı")
	assert_eq(result.diag, 0)


func test_p_tick_2_normal_match() -> void:
	var result := _measure(4, 20)
	_report("P-TICK-2", result, {"avg_ms": 0.3})
	assert_gt(result.avg_bullets, 19.0)


func test_p_maze_1_largest_map() -> void:
	var size := _config().get_int_pair("grid.max_size")
	var worst := 0.0
	for seed_value in 10:
		var start := Time.get_ticks_usec()
		_map(seed_value, size)
		worst = maxf(worst, (Time.get_ticks_usec() - start) / 1000.0)
	_report("P-MAZE-1", {"max_ms": worst}, {"max_ms": 50.0})
	assert_gt(worst, 0.0)


## 7 botun bir tick'teki toplam süresi (düşünme tick'leri dağıtılmıştır).
func test_p_bot_1_seven_bots() -> void:
	var cfg := _config()
	var samples := PackedInt64Array()
	for map_seed in 6:
		var sim := Simulation.new(cfg, _map(map_seed, Vector2i(18, 10)), map_seed)
		Spawner.place_tanks(sim, 8, cfg)
		var squad := BotSquad.new(
			cfg,
			sim.walls,
			map_seed,
			PackedInt32Array([1, 2, 3, 4, 5, 6, 7]),
			PackedStringArray(["hard", "hard", "hard", "hard", "hard", "hard", "hard"])
		)
		var inputs: Array[InputFrame] = []
		for i in 8:
			inputs.append(InputFrame.new())
		for tick in 600:
			# Kimse ölmesin: hep 7 bot ölçülür.
			for tank in sim.tanks:
				tank.alive = true
			var start := Time.get_ticks_usec()
			squad.update(sim, inputs)
			samples.append(Time.get_ticks_usec() - start)
			sim.step(inputs)
	samples.sort()
	var total := 0
	for sample in samples:
		total += sample
	var result := {
		"avg_ms": total / 1000.0 / samples.size(),
		"p90_ms": samples[int(samples.size() * 0.90)] / 1000.0,
		"p99_ms": samples[int(samples.size() * 0.99)] / 1000.0,
		"max_ms": samples[samples.size() - 1] / 1000.0,
		"bots": 7,
	}
	_report("P-BOT-1", result, {"avg_ms": 1.0})
	assert_gt(result.avg_ms, 0.0)


func after_all() -> void:
	var report := {
		"machine": OS.get_processor_name(),
		"engine": Engine.get_version_info().string,
		"debug_build": OS.is_debug_build(),
		"results": _results,
	}
	var file := FileAccess.open(RESULTS_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
