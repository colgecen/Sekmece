extends UiTestBase
## T-082: antrenman: rakipsiz, ölümsüz; nişan yolu 3 sekmeye kadar, çekirdek çözücüyle.


func _practising() -> Array:
	var app := _app()
	_button(app.screen, tr("menu.practice")).grab_focus()
	await _press("ui_accept")
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	if game != null:
		game.set_process(false)
	return [app, game]


func test_the_menu_starts_one_immortal_tank() -> void:
	var game: GameRoot = (await _practising())[1]
	assert_not_null(game)
	assert_eq(game.sim.tanks.size(), 1)
	assert_true(game.sim.tanks[0].immortal)
	assert_eq(game.hud.round_text(), tr("menu.practice"))
	assert_eq(game.hud.goal_text(), "")


func test_the_round_never_ends_and_nothing_is_recorded() -> void:
	var pair: Array = await _practising()
	var app: App = pair[0]
	var game: GameRoot = pair[1]
	game._unhandled_input(_key(KEY_Q, true))
	for frame in 1200:
		game.advance(1.0 / 60.0)
	assert_eq(game.round_number, 1)
	assert_true(game.sim.tanks[0].alive)
	assert_null(game.last_replay)
	assert_eq(game.recording.ticks, 0)
	assert_eq(app.stats.matches, 0)


## Önizlemenin köşeleri, gerçekten atılan merminin sekme noktalarıdır.
func test_preview_follows_the_real_bullet_for_three_bounces() -> void:
	var game: GameRoot = (await _practising())[1]
	var tank := game.sim.tanks[0]
	for angle: float in [0.3, 1.9, -2.4, -0.8]:
		tank.angle = angle
		tank.turret_angle = angle
		tank.prev_angle = angle
		tank.prev_turret_angle = angle
		game.advance(0.0)
		var path := game.aim_path.points()
		assert_between(path.size(), 2, 5, "namlu + en çok 4 duvar")
		var sim := game.sim
		while sim.bullets.count > 0:
			sim.bullets.remove(0)
		tank.cooldown = 0
		var frames: Array[InputFrame] = [InputFrame.new()]
		frames[0].fire_pressed = true
		var bounces: Array[Vector2] = []
		for tick in 900:
			sim.step(frames)
			frames[0].fire_pressed = false
			for e in sim.events.count:
				if sim.events.type[e] == EventQueue.Type.BOUNCE:
					bounces.append(Vector2(sim.events.x[e], sim.events.y[e]))
			if bounces.size() >= 4:
				break
		# İlk köşe namlu; sonrakiler sekmeler (namlu duvara dayalıysa ilk sekme olaysızdır).
		assert_eq(path.size(), 5, "kapalı haritada dört parça")
		for i in range(1, path.size()):
			assert_lt(path[i].distance_to(bounces[i - 1]), 1e-4, "açı=%.1f köşe=%d" % [angle, i])


func test_preview_hides_while_holding_a_weapon() -> void:
	var game: GameRoot = (await _practising())[1]
	game.advance(0.0)
	assert_false(game.aim_path.points().is_empty())
	game.sim.give_weapon(0, Weapon.Kind.LASER)
	game.advance(0.0)
	assert_true(game.aim_path.points().is_empty(), "lazerin kendi nişanı var")


func test_a_normal_match_has_no_preview() -> void:
	var app := _app()
	app.start_match(_two_humans(app), 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	assert_null(game.aim_path)
	assert_false(game.sim.tanks[0].immortal)


func test_escape_and_main_menu_leave_practice() -> void:
	var pair: Array = await _practising()
	var app: App = pair[0]
	var game: GameRoot = pair[1]
	game._unhandled_input(_key(KEY_ESCAPE, true))
	await wait_process_frames(2)
	assert_true(app.overlay is PauseMenu)
	_button(app.overlay, tr("pause.menu")).pressed.emit()
	await wait_process_frames(2)
	assert_true(app.screen is MainMenu)
	assert_eq(app.stats.matches, 0)


func test_practice_does_not_overwrite_the_remembered_match() -> void:
	var app := _app()
	app.settings.last_match = {"humans": 3, "bots": 2, "size": "large"}
	app.start_practice()
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	assert_eq(game.sim.walls.width, 18, "boyut son seçimden")
	assert_eq(app.settings.last_match, {"humans": 3, "bots": 2, "size": "large"})
