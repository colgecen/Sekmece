extends UiTestBase
## U-STAT-1 (sayaç artışı) ve maç sonu unvanları (T-059).

const PATH := "user://test_tmp/match_stats.json"


func before_each() -> void:
	_cleanup()


func after_all() -> void:
	_cleanup()
	DirAccess.remove_absolute("user://test_tmp")


func _cleanup() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _events(rows: Array) -> EventQueue:
	var queue := EventQueue.new()
	for row: Array in rows:
		queue.push(row[0], 0.0, 0.0, row[1], row[2])
	return queue


func test_tally_counts_shots_kills_and_self_hits() -> void:
	var tally := MatchTally.new(3)
	(
		tally
		. record(
			_events(
				[
					[EventQueue.Type.FIRE, 0, -1],
					[EventQueue.Type.FIRE, 0, -1],
					[EventQueue.Type.FIRE, 1, -1],
					[EventQueue.Type.BOUNCE, 4, 1],
					[EventQueue.Type.DEATH, 2, 0],
					[EventQueue.Type.DEATH, 1, 1],
				]
			)
		)
	)
	assert_eq(tally.shots, PackedInt32Array([2, 1, 0]))
	assert_eq(tally.kills, PackedInt32Array([1, 0, 0]))
	assert_eq(tally.self_hits, PackedInt32Array([0, 1, 0]))


func test_titles_pick_the_leaders_and_skip_empty_ones() -> void:
	var tally := MatchTally.new(3)
	assert_eq(tally.titles(), [] as Array[Array], "hiç atış yoksa unvan yok")
	tally.shots = PackedInt32Array([10, 4, 30])
	tally.kills = PackedInt32Array([2, 3, 3])
	tally.self_hits = PackedInt32Array([0, 2, 1])
	# [anahtar, tank, değer]: nişancı = isabet / atış (3/4 = %75).
	assert_eq(
		tally.titles(),
		(
			[["title.self", 1, "2"], ["title.sharp", 1, "75%"], ["title.shots", 2, "30"]]
			as Array[Array]
		)
	)


func test_a_lucky_single_shot_is_not_a_sharpshooter() -> void:
	var tally := MatchTally.new(2)
	tally.shots = PackedInt32Array([1, 8])
	tally.kills = PackedInt32Array([1, 2])
	assert_eq(tally.titles()[0], ["title.sharp", 1, "25%"])


func _play_match(winner: int) -> App:
	var app: App = load("res://src/ui/app.tscn").instantiate()
	app.settings_path = ""
	app.stats_path = PATH
	app.settings = Settings.new()
	app.settings.players[0].mode = PlayerControls.Mode.CLASSIC
	add_child_autofree(app)
	var setup := MatchConfig.defaults(app.config)
	setup.target = 1
	app.start_match(setup, 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.set_process(false)
	game._unhandled_input(_key(KEY_Q, true))
	game.advance(1.0 / 60.0)
	for i in game.sim.tanks.size():
		game.sim.tanks[i].alive = i == winner
	game.advance(1.0 / 60.0)
	await wait_process_frames(2)
	return app


func test_finished_matches_are_counted_saved_and_shown_on_the_menu() -> void:
	await _play_match(0)
	var app: App = await _play_match(1)
	var saved := Stats.load_from(PATH)
	assert_eq([saved.matches, saved.wins, saved.losses], [2, 1, 1])
	app.show_screen(&"menu")
	await wait_process_frames(2)
	assert_eq((app.screen as MainMenu).stat_values(), ["2", "1", "1"])


func test_match_end_shows_the_titles() -> void:
	var app: App = await _play_match(0)
	var end := app.overlay as MatchEnd
	var shooter := tr("setup.player") % 1
	assert_true(
		end.lines().has(tr("title.line") % [tr("title.shots"), shooter, "1"]), "%s" % [end.lines()]
	)


func test_laser_counts_as_a_shot_and_accuracy_never_exceeds_100() -> void:
	var tally := MatchTally.new(4)
	var rows: Array = [
		[EventQueue.Type.FIRE, 0, -1],
		[EventQueue.Type.FIRE, 0, -1],
		[EventQueue.Type.LASER, 0, -1],
		[EventQueue.Type.DEATH, 1, 0],
		[EventQueue.Type.DEATH, 2, 0],
		[EventQueue.Type.DEATH, 3, 0],
		[EventQueue.Type.DEATH, 1, 0],
	]
	tally.record(_events(rows))
	assert_eq(tally.shots[0], 3)
	for title: Array in tally.titles():
		if title[0] == "title.sharp":
			assert_eq(title[2], "100%")
