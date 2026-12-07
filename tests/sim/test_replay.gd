extends BotTestBase
## S-DET-3 ve T-080: kayıt -> dosya baytları -> oynatma aynı sonucu verir.

const VERSION := "1.2.3"
const DIR := "user://test_tmp/replays"


func after_all() -> void:
	_cleanup()
	DirAccess.remove_absolute("user://test_tmp")


func before_each() -> void:
	_cleanup()


func _cleanup() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for name in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(name))
	DirAccess.remove_absolute(DIR)


## Botlu bir turu kaydeder; [kayıt, son özet, alınan silah sayısı]
func _record(seed_value: int, preset: String, ticks: int) -> Array:
	var base := _config()
	var rules := MatchRules.apply(base, preset)
	var size := Vector2i(12, 7)
	var colors := PackedStringArray(["ff0000", "00ff00", "0000ff", "ffff00"])
	var bots := PackedStringArray(["", "hard", "normal", "easy"])
	var replay := Replay.start(VERSION, base, preset, {}, size, seed_value, colors, bots)
	var sim := replay.create_simulation(base)
	var squad := BotSquad.new(
		rules,
		sim.walls,
		seed_value,
		PackedInt32Array([1, 2, 3]),
		PackedStringArray(["hard", "normal", "easy"])
	)
	var frames := _frames(sim)
	var rng := Pcg32.new(seed_value)
	var pickups := 0
	for tick in ticks:
		# Kimse ölmesin: tur uzasın, silah kutuları toplansın.
		for tank in sim.tanks:
			tank.alive = true
		# İnsan yerine rastgele girdi: yön, fare nişanı, iptal ve dönüş stili de kayda girsin.
		if tick % 45 == 0:
			frames[0].move_x = rng.next_bounded(3) - 1
			frames[0].move_y = rng.next_bounded(3) - 1
			frames[0].fire = rng.next_bounded(2) == 0
			sim.tanks[0].instant_turn = rng.next_bounded(2) == 0
		frames[0].fire_pressed = rng.next_bounded(40) == 0
		frames[0].cancel = rng.next_bounded(200) == 0
		frames[0].aim_angle = rng.next_float() * TAU - PI if rng.next_bounded(4) > 0 else NAN
		_walk_to_crate(sim, frames[0])
		squad.update(sim, frames)
		replay.record(frames, sim.tanks)
		sim.step(frames)
		pickups += _count_events(sim, EventQueue.Type.PICKUP)
	replay.finish(sim.state_hash())
	return [replay, sim.state_hash(), pickups]


## "İnsan" tankı ilk kutuya yürür: kayıtta silah alınıp kullanılsın.
func _walk_to_crate(sim: Simulation, frame: InputFrame) -> void:
	if sim.pickups.count == 0:
		return
	var tank := sim.tanks[0]
	var cell := Vector2i(floori(tank.x), floori(tank.y))
	var field := FlowField.new()
	field.build(sim.walls.maze, Vector2i(floori(sim.pickups.x[0]), floori(sim.pickups.y[0])))
	var next := field.next_cell(cell)
	frame.move_x = int(signf(snappedf(next.x + 0.5 - tank.x, 0.1)))
	frame.move_y = int(signf(snappedf(next.y + 0.5 - tank.y, 0.1)))


func _play_back(replay: Replay) -> Simulation:
	var player := ReplayPlayer.new(replay, _config())
	var guard := 0
	while not player.finished() and guard < 100000:
		player.step()
		guard += 1
	assert_true(player.matches(), "son özet aslıyla aynı")
	return player.sim


func test_a_bot_round_replays_to_the_same_hash() -> void:
	for seed_value in [3, 11, 29]:
		var replay := Replay.start(
			VERSION,
			_config(),
			"classic",
			{},
			Vector2i(8, 5),
			seed_value,
			PackedStringArray(["ff0000", "00ff00"]),
			PackedStringArray(["hard", "normal"])
		)
		var sim := replay.create_simulation(_config())
		var squad := _squad(sim, [0, 1], ["hard", "normal"], seed_value)
		var frames := _frames(sim)
		for tick in 2400:
			squad.update(sim, frames)
			replay.record(frames, sim.tanks)
			sim.step(frames)
		replay.finish(sim.state_hash())
		var loaded := Replay.from_bytes(replay.to_bytes())
		assert_not_null(loaded)
		assert_eq(loaded.ticks, 2400)
		assert_eq(_play_back(loaded).state_hash(), sim.state_hash(), "tohum=%d" % seed_value)


func test_rules_weapons_aim_and_turn_style_are_all_reproduced() -> void:
	var taken := 0
	for preset: String in ["chaos", "fast"]:
		var recorded := _record(7, preset, 6000)
		var replay: Replay = recorded[0]
		var loaded := Replay.from_bytes(replay.to_bytes())
		assert_eq(loaded.preset, preset)
		var player := ReplayPlayer.new(loaded, _config())
		while not player.finished():
			# Kayıtta yapılan diriltme oynatmada da aynen yapılır.
			for tank in player.sim.tanks:
				tank.alive = true
			player.step()
		assert_eq(player.sim.state_hash(), recorded[1], preset)
		taken += recorded[2]
	gut.p("kayıtta alınan silah kutusu: %d" % taken)
	assert_gt(taken, 5)


func test_header_round_trips_and_the_file_is_small() -> void:
	var replay := Replay.start(
		VERSION,
		_config(),
		"custom",
		{"max_bullets": 2, "frequency": "often"},
		Vector2i(40, 22),
		4_000_000_000,
		PackedStringArray(["123456", "abcdef"]),
		PackedStringArray(["", "easy"])
	)
	var sim := replay.create_simulation(_config())
	assert_eq(sim.gun.max_per_tank, 2)
	var frames := _frames(sim)
	for tick in 120 * 60:
		replay.record(frames, sim.tanks)
	replay.finish(-5)
	var bytes := replay.to_bytes()
	assert_lt(bytes.size(), 4000, "bir dakikalık sakin tur sıkışır")
	var loaded := Replay.from_bytes(bytes)
	assert_eq(loaded.version, VERSION)
	assert_eq(loaded.seed_value, 4_000_000_000)
	assert_eq(loaded.size, Vector2i(40, 22))
	assert_eq(loaded.custom, {"max_bullets": 2, "frequency": "often"})
	assert_eq(loaded.colors, PackedStringArray(["123456", "abcdef"]))
	assert_eq(loaded.bots, PackedStringArray(["", "easy"]))
	assert_eq(loaded.final_hash, -5)


func test_other_version_or_other_balance_is_incompatible() -> void:
	var replay: Replay = _record(1, "classic", 10)[0]
	assert_true(replay.compatible(VERSION, _config()))
	assert_false(replay.compatible("9.9.9", _config()))
	var data := _config().snapshot()
	data["bullet"]["speed"] = 3.6
	assert_false(replay.compatible(VERSION, Config.from_dict(data)))


func test_damaged_files_are_rejected_without_errors() -> void:
	var bytes := (_record(2, "classic", 200)[0] as Replay).to_bytes()
	assert_null(Replay.from_bytes(PackedByteArray()))
	assert_null(Replay.from_bytes("merhaba".to_utf8_buffer()))
	for cut in [3, 4, 10, bytes.size() / 2, bytes.size() - 1]:
		assert_null(Replay.from_bytes(bytes.slice(0, cut)), "kesik=%d" % cut)
	var rng := Pcg32.new(5)
	var rejected := 0
	for trial in 300:
		var broken := bytes.duplicate()
		broken[rng.next_bounded(broken.size())] ^= 1 + rng.next_bounded(255)
		var loaded := Replay.from_bytes(broken)
		if loaded == null:
			rejected += 1
	assert_gt(rejected, 250, "bozulma sağlamayla yakalanır")


func test_store_keeps_the_last_three_rounds() -> void:
	var store := ReplayStore.new(DIR, 3)
	for seed_value in 5:
		store.save(_record(seed_value, "classic", 5)[0])
	assert_eq(store.files().size(), 3)
	assert_eq(store.load_latest().seed_value, 4)
	# Yeniden açılan depo numaralamayı sürdürür.
	var reopened := ReplayStore.new(DIR, 3)
	reopened.save(_record(9, "classic", 5)[0])
	assert_eq(reopened.load_latest().seed_value, 9)
	assert_eq(reopened.files().size(), 3)


## Sağlaması doğru ama içeriği saçma dosyalar (elle düzenlenmiş / paylaşılmış kayıt).
func test_forged_files_are_refused() -> void:
	var make := func() -> Replay: return _record(2, "classic", 50)[0]
	var forged: Array[Replay] = []
	var huge: Replay = make.call()
	huge.size = Vector2i(65535, 65535)
	forged.append(huge)
	var tiny: Replay = make.call()
	tiny.size = Vector2i(1, 1)
	forged.append(tiny)
	var small: Replay = make.call()
	small.size = Vector2i(5, 3)
	assert_false(small.compatible(VERSION, _config()), "oyunda olmayan boyut oynatılmaz")
	var colour: Replay = make.call()
	colour.colors[0] = "zzz"
	forged.append(colour)
	var rules: Replay = make.call()
	rules.preset = "nope"
	forged.append(rules)
	var bot: Replay = make.call()
	bot.bots[1] = "god"
	forged.append(bot)
	for i in forged.size():
		assert_null(Replay.from_bytes(forged[i].to_bytes()), "sahte %d" % i)


func test_forged_lengths_do_not_crash_the_reader() -> void:
	var replay: Replay = _record(2, "classic", 50)[0]
	var packed := replay.inputs.compress(FileAccess.COMPRESSION_ZSTD)
	var bytes := replay.to_bytes()
	# Sıkıştırılmış uzunluk, verinin hemen önündedir; sürüm metninin uzunluğu başlıktan sonra.
	for at: int in [bytes.size() - packed.size() - 4, 12]:
		for length: int in [0x7FFFFFFF, 0x00FFFFFF]:
			var broken := bytes.duplicate()
			broken.encode_u32(at, length)
			broken.encode_s64(4, Simulation.fnv1a(broken.slice(12)))
			assert_null(Replay.from_bytes(broken), "konum=%d uzunluk=%d" % [at, length])
