extends InputTestBase
## T-111: 1. oyuncu hiçbir ayar yapmadan WASD ile yürür, sol tıkla ateş eder.

const PATH := "user://test_tmp/default_controls.json"
const MOUSE_MODE := PlayerControls.Mode.MOUSE
const CLASSIC_MODE := PlayerControls.Mode.CLASSIC


func after_each() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _load(text: String) -> Settings:
	DirAccess.make_dir_recursive_absolute("user://test_tmp")
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return Settings.load_from(PATH)


## Eski (sürüm 1) bir dosya: verilen klasik ateş tuşu ve modla.
func _old_file(mode: String, fire: String) -> String:
	var data := Settings.new().to_dict()
	data.version = 1
	data.controls.players[0].mode = mode
	data.controls.players[0].bindings.classic.fire = [fire, null]
	return JSON.stringify(data)


func test_a_new_player_one_uses_mouse_mode() -> void:
	var settings := Settings.new()
	assert_eq(settings.players[0].mode, MOUSE_MODE)
	for i in [1, 2, 3]:
		assert_eq(settings.players[i].mode, CLASSIC_MODE, "oyuncu %d" % (i + 1))


func test_wasd_moves_and_the_left_button_fires_out_of_the_box() -> void:
	var router := InputRouter.new([Settings.new().players[0]] as Array[PlayerControls])
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	router.handle_event(key)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	router.handle_event(click)
	var frame := router.sample()[0]
	assert_eq(frame.move_y, -1)
	assert_true(frame.fire_pressed)


func test_an_untouched_old_file_moves_to_mouse_mode() -> void:
	var settings := _load(_old_file("classic", "key:Q"))
	assert_eq(settings.players[0].mode, MOUSE_MODE)
	assert_false(settings.recovered)


func test_an_old_file_with_chosen_controls_is_kept() -> void:
	assert_eq(_load(_old_file("classic", "key:Space")).players[0].mode, CLASSIC_MODE)
	assert_eq(_load(_old_file("direction", "key:Q")).players[0].mode, PlayerControls.Mode.DIRECTION)


func test_classic_chosen_later_stays() -> void:
	var settings := Settings.new()
	settings.players[0].mode = CLASSIC_MODE
	settings.save_to(PATH)
	assert_eq(Settings.load_from(PATH).players[0].mode, CLASSIC_MODE)


func test_reset_returns_to_the_default_mode() -> void:
	var settings := Settings.new()
	settings.players[0].mode = CLASSIC_MODE
	BindingEditor.reset_player(settings.players, 0)
	assert_eq(settings.players[0].mode, MOUSE_MODE)


func test_a_plugged_in_pad_does_not_take_the_mouse_away() -> void:
	var router := InputRouter.new([Settings.new().players[0]] as Array[PlayerControls])
	router.assign_pads(PackedInt32Array([0]))
	assert_eq(router.pad_of(0), 0, "kol da çalışır")
	assert_eq(router.mouse_player, 0, "fare de")
