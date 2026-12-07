extends UiTestBase
## T-081: maç sonunda "Son Turu İzle": normal / yavaş, uyumsuz kayıt uyarısı.


## Tek turluk maçı oynatıp bitirir (bot duran oyuncuyu vurur); [uygulama, oyun]
func _ended() -> Array:
	var app := _app()
	var setup := MatchConfig.defaults(app.config)
	setup.target = 1
	setup.size = "small"
	setup.difficulty = "hard"
	app.start_match(setup, 21)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.set_process(false)
	for frame in 3600:
		game.advance(1.0 / 30.0)
		if game.match_state.is_over():
			break
	await wait_process_frames(2)
	return [app, game]


func _watching() -> Array:
	var pair: Array = await _ended()
	var app: App = pair[0]
	var watch := _button(app.overlay, tr("end.watch"))
	watch.grab_focus()
	await _press("ui_accept")
	await wait_process_frames(1)
	var viewer := app.overlay as ReplayViewer
	if viewer != null:
		viewer.set_process(false)
	return [app, pair[1], viewer]


func test_watch_button_opens_the_last_round() -> void:
	var pair: Array = await _ended()
	var app: App = pair[0]
	assert_true((pair[1] as GameRoot).match_state.is_over())
	var watch := _button(app.overlay, tr("end.watch"))
	assert_false(watch.disabled)
	assert_eq(watch.focus_mode, Control.FOCUS_ALL)
	watch.pressed.emit()
	await wait_process_frames(2)
	assert_true(app.overlay is ReplayViewer)


func test_it_plays_the_whole_round_and_ends_like_the_original() -> void:
	var parts: Array = await _watching()
	var viewer: ReplayViewer = parts[2]
	var total := viewer.player.replay.ticks
	for frame in total:
		viewer.advance(1.0 / 60.0)
		if viewer.player.finished():
			break
	assert_true(viewer.player.matches())
	assert_eq(viewer.status_text(), tr("replay.done"))


func test_slow_motion_plays_fewer_ticks_for_the_same_time() -> void:
	var viewer: ReplayViewer = (await _watching())[2]
	viewer.restart()
	for frame in 10:
		viewer.advance(1.0 / 60.0)
	var normal := viewer.player.tick
	viewer.speed.choose(1)
	viewer.restart()
	assert_eq(viewer.player.tick, 0)
	for frame in 10:
		viewer.advance(1.0 / 60.0)
	assert_between(normal, 19, 21)
	assert_between(viewer.player.tick, 5, 7, "0.3 hız")


func test_a_recording_from_another_version_is_refused_with_a_warning() -> void:
	var pair: Array = await _ended()
	var app: App = pair[0]
	var game: GameRoot = pair[1]
	game.last_replay.version = "0.0.0-old"
	_button(app.overlay, tr("end.watch")).pressed.emit()
	await wait_process_frames(2)
	var viewer := app.overlay as ReplayViewer
	assert_null(viewer.player)
	assert_eq(viewer.status_text(), tr("replay.incompatible"))
	viewer.advance(1.0)


func test_a_recording_that_diverges_says_so() -> void:
	var parts: Array = await _watching()
	var viewer: ReplayViewer = parts[2]
	viewer.player.replay.final_hash += 1
	for frame in 10000:
		viewer.advance(1.0 / 30.0)
		if viewer.player.finished():
			break
	assert_eq(viewer.status_text(), tr("replay.mismatch"))


func test_escape_returns_to_the_result_without_counting_the_match_again() -> void:
	var parts: Array = await _watching()
	var app: App = parts[0]
	var matches := app.stats.matches
	await _press("ui_cancel")
	await wait_process_frames(2)
	assert_true(app.overlay is MatchEnd)
	assert_eq(app.stats.matches, matches)
	assert_eq((_focused() as Button).text, tr("end.again"))
