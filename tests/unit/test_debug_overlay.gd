extends InputTestBase
## T-038: F3 kaplaması: tick süresi, mermi sayısı, harita kodu, FPS; kapalıyken maliyet yok.


func _game() -> GameRoot:
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.settings_path = ""  # gerçek kullanıcı ayarına dokunma
	add_child_autofree(game)
	game.set_process(false)
	return game


func test_overlay_does_not_exist_until_f3() -> void:
	var game := _game()
	assert_null(game.debug_overlay)
	game.advance(1.0 / 60.0)
	assert_eq(game.last_step_usec, -1, "kapalıyken süre ölçülmez")


func test_f3_shows_and_hides_it() -> void:
	var game := _game()
	game._unhandled_input(_key(KEY_F3, true))
	assert_not_null(game.debug_overlay)
	game.advance(1.0 / 60.0)
	assert_gte(game.last_step_usec, 0)
	var text := game.debug_overlay.text()
	assert_string_contains(text, SeedCode.encode(game.round_seed))
	assert_string_contains(text, tr("debug.bullets") % game.sim.bullets.count)
	game._unhandled_input(_key(KEY_F3, true))
	assert_null(game.debug_overlay)
