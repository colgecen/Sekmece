extends InputTestBase
## T-042: kol takılınca bildirim, çıkarılınca duraklama; geri takınca ya da Enter ile devam.


func _game() -> GameRoot:
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.settings_path = ""  # gerçek kullanıcı ayarına dokunma
	add_child_autofree(game)
	game.set_process(false)
	# Test makinesinde takılı gerçek kol varsa sonucu etkilemesin.
	game.router.assign_pads(PackedInt32Array())
	return game


func test_connecting_shows_a_notice() -> void:
	var game := _game()
	game.on_pad_changed(0, true)
	assert_eq(game.router.pad_of(1), 0)
	assert_eq(game.hud.notice_text(), tr("pad.connected") % 2)
	game.advance(3.0)
	assert_eq(game.hud.notice_text(), "", "bildirim kaybolur")


func test_unplugging_a_used_pad_pauses_the_game() -> void:
	var game := _game()
	game.on_pad_changed(0, true)
	game.on_pad_changed(0, false)
	assert_eq(game.hud.notice_text(), tr("pad.disconnected") % 2)
	var tick := game.sim.tick
	game.advance(0.5)
	assert_eq(game.sim.tick, tick, "duraklar")
	assert_eq(game.hud.notice_text(), tr("pad.disconnected") % 2, "uyarı kalır")
	game.on_pad_changed(0, true)
	game.advance(1.0 / 60.0)
	assert_eq(game.sim.tick, tick + 2, "geri takınca devam")


func test_enter_resumes_without_the_pad() -> void:
	var game := _game()
	game.on_pad_changed(0, true)
	game.on_pad_changed(0, false)
	var tick := game.sim.tick
	game._unhandled_input(_key(KEY_ENTER, true))
	game.advance(1.0 / 60.0)
	assert_eq(game.sim.tick, tick + 2)
	assert_eq(game.hud.notice_text(), "")


func test_unplugging_an_unused_pad_does_not_pause() -> void:
	var game := _game()
	game.on_pad_changed(7, false)
	var tick := game.sim.tick
	game.advance(1.0 / 60.0)
	assert_eq(game.sim.tick, tick + 2)


func test_focus_and_pad_pause_are_independent() -> void:
	var game := _game()
	game.on_pad_changed(0, true)
	game.on_pad_changed(0, false)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	var tick := game.sim.tick
	game.advance(0.1)
	assert_eq(game.sim.tick, tick, "odak dönünce kol duraklaması sürer")


func test_pad_signal_is_connected() -> void:
	var game := _game()
	assert_true(Input.joy_connection_changed.is_connected(game.on_pad_changed))
