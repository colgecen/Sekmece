extends InputTestBase
## U-SET-1: settings.json gidiş-dönüş, bozuk dosya -> varsayılan + .bak, sürüm göçü, atomik yazma.

const DIR := "user://test_tmp"
const PATH := "user://test_tmp/settings.json"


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


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_missing_file_gives_defaults_without_a_warning() -> void:
	var settings := Settings.load_from(PATH)
	assert_false(settings.recovered)
	assert_eq(settings.language, "auto")
	assert_eq(settings.players.size(), 4)
	assert_true(settings.slow_motion)
	assert_false(FileAccess.file_exists(PATH), "yalnız okumak dosya yazmaz")


func test_round_trip_keeps_every_value() -> void:
	var settings := Settings.new()
	settings.language = "tr"
	settings.master_volume = 0.4
	settings.sfx_volume = 0.7
	settings.fullscreen = true
	settings.vsync = false
	settings.screen_shake = false
	settings.slow_motion = false
	settings.track_trails = false
	settings.tank_numbers = true
	settings.high_contrast = true
	settings.bounce_sparks = false
	settings.last_match = {"target": 20, "size": "large"}
	var second := settings.players[1]
	second.mode = PlayerControls.Mode.DIRECTION
	second.instant_turn = false
	second.click_to_move = true
	second.gamepad = 2
	settings.players[2].gamepad = PlayerControls.PAD_NONE
	second.set_binding(PlayerControls.Mode.CLASSIC, "fire", 1, Binding.pad_button(0, JOY_BUTTON_X))
	second.set_binding(PlayerControls.Mode.DIRECTION, "fire", 0, Binding.NONE)
	assert_eq(settings.save_to(PATH), OK)
	var loaded := Settings.load_from(PATH)
	assert_false(loaded.recovered)
	assert_eq(loaded.to_dict(), settings.to_dict())
	assert_eq(loaded.players[1].gamepad, 2)
	assert_eq(loaded.players[1].get_binding(PlayerControls.Mode.DIRECTION, "fire", 0), Binding.NONE)


func test_file_matches_the_documented_shape() -> void:
	Settings.new().save_to(PATH)
	var data: Dictionary = JSON.parse_string(_read(PATH))
	assert_eq(int(data.version), 1)
	var first: Dictionary = data.controls.players[0]
	assert_eq(first.mode, "classic")
	assert_eq(first.turn_style, "instant")
	assert_eq(first.mouse_move, "keys")
	assert_eq(first.gamepad, "auto")
	assert_eq(first.bindings.classic.fire, ["key:Q", null])
	assert_eq(first.bindings.mouse.fire, ["mouse:1", null])


func test_corrupt_file_is_kept_as_bak_and_defaults_are_used() -> void:
	for text: String in ["{ not json", "[1, 2]", "", "\u0001\u0002"]:
		_cleanup()
		_write(PATH, text)
		var settings := Settings.load_from(PATH)
		assert_true(settings.recovered, "'%s'" % text)
		assert_eq(settings.language, "auto")
		assert_false(FileAccess.file_exists(PATH), "bozuk dosya taşınır")
		assert_true(FileAccess.file_exists(PATH + ".bak"))


func test_one_bad_value_only_resets_that_value_and_backs_up_the_file() -> void:
	var data := Settings.new().to_dict()
	data.language = "tr"
	data.audio.master = "loud"
	data.video.vsync = false
	data.controls.players[0].bindings.classic.fire = ["key:NoSuchKey", null]
	data.controls.players[0].mode = "direction"
	var text := JSON.stringify(data)
	_write(PATH, text)
	var settings := Settings.load_from(PATH)
	assert_true(settings.recovered)
	assert_eq(settings.language, "tr", "sağlam değerler korunur")
	assert_false(settings.vsync)
	assert_eq(settings.players[0].mode, PlayerControls.Mode.DIRECTION)
	assert_eq(settings.master_volume, 1.0)
	var fire := settings.players[0].get_binding(PlayerControls.Mode.CLASSIC, "fire", 0)
	assert_eq(Binding.to_text(fire), "key:Q", "bozuk atama varsayılana döner")
	assert_eq(_read(PATH + ".bak"), text, "aslı yedeklenir")


func test_hostile_shapes_never_crash() -> void:
	for text: String in [
		'{"version":1,"audio":5,"video":[],"controls":{"players":"x"}}',
		'{"version":1,"controls":{"players":[null,3,{"bindings":7}]}}',
		'{"version":1,"controls":{"players":[{"bindings":{"classic":{"fire":"key:Q"}}}]}}',
		'{"version":"one"}',
		'{"version":1,"controls":{"players":[{"gamepad":99.5,"mode":4}]}}',
	]:
		_cleanup()
		_write(PATH, text)
		var settings := Settings.load_from(PATH)
		assert_eq(settings.players.size(), 4, text)
		assert_true(settings.recovered, text)


func test_unknown_extra_keys_and_missing_keys_are_not_errors() -> void:
	_write(PATH, '{"version":1,"language":"en","future_thing":true}')
	var settings := Settings.load_from(PATH)
	assert_false(settings.recovered)
	assert_eq(settings.language, "en")
	assert_true(settings.vsync)


func test_versionless_file_is_migrated() -> void:
	_write(PATH, '{"language":"tr","video":{"vsync":false}}')
	var settings := Settings.load_from(PATH)
	assert_false(settings.recovered)
	assert_eq(settings.language, "tr")
	assert_false(settings.vsync)
	assert_eq(int(settings.to_dict().version), Settings.VERSION)


func test_file_from_a_newer_game_is_preserved() -> void:
	var text := '{"version":99,"language":"tr"}'
	_write(PATH, text)
	var settings := Settings.load_from(PATH)
	assert_true(settings.recovered)
	assert_eq(_read(PATH + ".bak"), text)


func test_save_replaces_the_file_and_leaves_no_temp() -> void:
	var settings := Settings.new()
	settings.save_to(PATH)
	settings.language = "en"
	assert_eq(settings.save_to(PATH), OK)
	assert_eq(Settings.load_from(PATH).language, "en")
	assert_false(FileAccess.file_exists(PATH + ".tmp"))


func test_interrupted_write_falls_back_to_the_temp_file() -> void:
	# Yazma ile yeniden adlandırma arasında kapanma: asıl dosya yok, .tmp tam.
	var settings := Settings.new()
	settings.language = "tr"
	_write(PATH + ".tmp", JSON.stringify(settings.to_dict()))
	assert_eq(Settings.load_from(PATH).language, "tr")


func test_half_written_temp_file_does_not_damage_the_real_one() -> void:
	var settings := Settings.new()
	settings.language = "en"
	settings.save_to(PATH)
	_write(PATH + ".tmp", '{"version":1,"lang')
	var loaded := Settings.load_from(PATH)
	assert_eq(loaded.language, "en")
	assert_false(loaded.recovered)
