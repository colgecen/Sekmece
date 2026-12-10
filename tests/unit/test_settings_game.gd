extends InputTestBase
## T-043: oyun ayar dosyasını kullanır; komut satırı seçenekleri dosyayı değiştirmez.

const PATH := "user://test_tmp/game_settings.json"


func before_each() -> void:
	_cleanup()


func after_all() -> void:
	_cleanup()
	# Boşsa klasörü de kaldır.
	DirAccess.remove_absolute("user://test_tmp")


func _cleanup() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _game() -> GameRoot:
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.settings_path = PATH
	add_child_autofree(game)
	game.set_process(false)
	return game


func test_first_start_writes_a_default_file() -> void:
	_game()
	assert_true(FileAccess.file_exists(PATH))
	assert_false(Settings.load_from(PATH).recovered)


func test_saved_bindings_and_options_are_used() -> void:
	var settings := Settings.new()
	settings.players[0].mode = PlayerControls.Mode.CLASSIC
	settings.players[0].set_binding(PlayerControls.Mode.CLASSIC, "fire", 0, Binding.key(KEY_SPACE))
	settings.high_contrast = true
	settings.bounce_sparks = false
	settings.slow_motion = false
	settings.save_to(PATH)
	var game := _game()
	game._unhandled_input(_key(KEY_SPACE, true))
	game.advance(1.0 / 60.0)
	assert_gt(game.sim.bullets.count, 0, "kayıtlı tuş ateş eder")
	assert_true(game.board.bullets.high_contrast)
	assert_false(game.board.bullets.sparks_enabled)
	game.sim.tanks[1].alive = false
	game.advance(1.0 / 60.0)
	assert_eq(game.time_scale, 1.0, "ağır çekim kapalı")


func test_launch_modes_override_without_changing_the_saved_settings() -> void:
	var settings := Settings.new()
	var options := LaunchOptions.parse(
		PackedStringArray(["--modes=direction,mouse"]), Config.load_default()
	)
	var controls := options.controls(settings)
	assert_eq(controls[0].mode, PlayerControls.Mode.DIRECTION)
	assert_eq(controls[1].mode, PlayerControls.Mode.MOUSE)
	assert_eq(settings.players[0].mode, PlayerControls.Mode.MOUSE, "ayar aynen kalır")


func test_damaged_file_still_starts_and_says_so() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	FileAccess.open(PATH, FileAccess.WRITE).store_string("{ broken")
	var game := _game()
	assert_eq(game.sim.tanks.size(), 2)
	assert_eq(game.hud.notice_text(), tr("error.settings_corrupt"))
