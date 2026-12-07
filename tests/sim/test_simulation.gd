extends TankTestBase
## S-DET-1 (determinizm), S-DET-2 (çizim hızından bağımsızlık) ve tick sırası.

const TANKS := 8
const SIZE := Vector2i(12, 7)


## Sekiz tanklı, tohumlu bir oyun. Aynı tohum = aynı harita ve yerleşim.
func _game(seed_value: int) -> Simulation:
	var sim := Simulation.new(_config(), _map(SIZE, seed_value), seed_value)
	for i in TANKS:
		sim.add_tank(i % 4 * 3 + 1.5, floorf(i / 4.0) * 4.0 + 1.5, i * 0.7)
	return sim


func _frames() -> Array[InputFrame]:
	var frames: Array[InputFrame] = []
	for i in TANKS:
		frames.append(InputFrame.new())
	return frames


## Girdiler yalnız tick numarasına bağlıdır: her koşu aynı diziyi üretir.
func _script_inputs(frames: Array[InputFrame], tick: int) -> void:
	var rng := Pcg32.new(tick, 3)
	for i in frames.size():
		var input := frames[i]
		if (tick + i * 7) % 30 == 0:
			input.turn = rng.next_bounded(3) - 1
			input.thrust = [1, 1, -1, 0][rng.next_bounded(4)]
		input.fire_pressed = rng.next_bounded(40) == 0
		input.fire = input.fire_pressed


## Ölenleri belli aralıkla, kimsenin olmadığı bir hücrede diriltir (test hep hareketli kalsın).
func _revive(sim: Simulation) -> void:
	for tank in sim.tanks:
		if tank.alive:
			continue
		for cell in SIZE.x * SIZE.y:
			var x := cell % SIZE.x + 0.5
			@warning_ignore("integer_division")
			var y := cell / SIZE.x + 0.5
			var free := true
			for other in sim.tanks:
				if other.alive and absf(other.x - x) < 1.0 and absf(other.y - y) < 1.0:
					free = false
			if free:
				tank.place(x, y, 0.0)
				tank.alive = true
				break


## `ticks` adım koşturur; her 100 tick'te bir hash toplar.
func _run(seed_value: int, ticks: int, flip_at: int = -1) -> Dictionary:
	var sim := _game(seed_value)
	var frames := _frames()
	var hashes: Array[int] = []
	var deaths := 0
	var shots := 0
	var bounces := 0
	for tick in ticks:
		_script_inputs(frames, tick)
		if tick == flip_at:
			# Hepsini değiştir: tek bir tank o an ölü olabilir ve girdisi yok sayılır.
			for input in frames:
				input.turn = 1 if input.turn != 1 else -1
		if tick % 240 == 0:
			_revive(sim)
		sim.step(frames)
		for e in sim.events.count:
			match sim.events.type[e]:
				EventQueue.Type.DEATH:
					deaths += 1
				EventQueue.Type.FIRE:
					shots += 1
				EventQueue.Type.BOUNCE:
					bounces += 1
		if (tick + 1) % 100 == 0:
			hashes.append(sim.state_hash())
	return {
		"hashes": hashes,
		"deaths": deaths,
		"shots": shots,
		"bounces": bounces,
		"diag": sim.bullets.diag,
		"dropped": sim.events.dropped,
	}


func test_fnv1a_matches_published_vectors() -> void:
	assert_eq(Simulation.fnv1a(PackedByteArray()), -3750763034362895579)
	assert_eq(Simulation.fnv1a("a".to_utf8_buffer()), -5808556873153909620)
	assert_eq(Simulation.fnv1a("foobar".to_utf8_buffer()), -8821353812377114648)


func test_same_seed_and_inputs_give_identical_hashes() -> void:
	var a := _run(42, 10000)
	var b := _run(42, 10000)
	var ha: Array[int] = a.hashes
	var hb: Array[int] = b.hashes
	assert_eq(ha.size(), 100)
	for i in ha.size():
		assert_eq(ha[i], hb[i], "tick=%d" % ((i + 1) * 100))
	gut.p("atış=%d sekme=%d ölüm=%d" % [a.shots, a.bounces, a.deaths])
	assert_gt(a.shots, 200, "koşu gerçekten hareketli olmalı")
	assert_gt(a.bounces, 200)
	assert_gt(a.deaths, 20)
	assert_eq(a.diag, 0)
	assert_eq(a.dropped, 0)


func test_one_changed_input_changes_the_hash() -> void:
	var a: Array[int] = _run(42, 600).hashes
	var b: Array[int] = _run(42, 600, 300).hashes
	assert_eq(a[2], b[2], "değişiklikten önce aynı")
	assert_ne(a[3], b[3], "sonra farklı")


func test_different_seed_changes_the_hash() -> void:
	assert_ne(_run(1, 100).hashes[0], _run(2, 100).hashes[0])


func test_result_does_not_depend_on_the_frame_rate() -> void:
	var finals: Array[int] = []
	for hz: int in [30, 60, 144, 240]:
		var sim := _game(7)
		var frames := _frames()
		var stepper := FixedStepper.new(
			_config().get_int("sim.tick_hz"), _config().get_int("sim.max_steps_per_frame")
		)
		var frame_count := 0
		# Üst sınır: adım ilerlemeyi bırakırsa test sonsuza dek dönmesin, düşsün.
		while sim.tick < 1800 and frame_count < 3600:
			frame_count += 1
			for s in stepper.advance(1.0 / hz):
				if sim.tick >= 1800:
					break
				_script_inputs(frames, sim.tick)
				sim.step(frames)
		finals.append(sim.state_hash())
	assert_eq(finals, [finals[0], finals[0], finals[0], finals[0]] as Array[int])


func test_reading_the_hash_does_not_change_the_state() -> void:
	var sim := _game(3)
	var frames := _frames()
	sim.step(frames)
	assert_eq(sim.state_hash(), sim.state_hash())


func test_events_only_hold_the_last_tick() -> void:
	var sim := _game(3)
	var frames := _frames()
	frames[0].fire_pressed = true
	sim.step(frames)
	assert_eq(sim.events.count, 1)
	frames[0].fire_pressed = false
	sim.step(frames)
	assert_eq(sim.events.count, 0)


func test_simultaneous_point_blank_shots_kill_both() -> void:
	# Sıra avantajı yok: tick başında canlı olan o tick ateş edebilir.
	var sim := Simulation.new(_config(), _box(Vector2i(8, 8)), 1)
	sim.add_tank(4.0, 4.0, 0.0)
	sim.add_tank(4.4, 4.0, PI)
	var frames := _frames()
	frames[0].fire_pressed = true
	frames[1].fire_pressed = true
	sim.step(frames)
	assert_eq(sim.alive_count(), 0, "berabere")


func test_tick_does_not_create_objects() -> void:
	var sim := _game(5)
	var frames := _frames()
	for tick in 200:
		_script_inputs(frames, tick)
		sim.step(frames)
	var before := Performance.get_monitor(Performance.OBJECT_COUNT)
	for tick in 600:
		sim.step(frames)
	assert_eq(Performance.get_monitor(Performance.OBJECT_COUNT), before)
