extends InputTestBase
## T-040: atama modeli (CONTROLS §3, §4): 4 oyuncu varsayılanları, mod başına ayrı atama.

const CLASSIC := PlayerControls.Mode.CLASSIC
const DIRECTION := PlayerControls.Mode.DIRECTION
const MOUSE := PlayerControls.Mode.MOUSE


## Oyuncunun bir modundaki birincil atamalar, eylem sırasıyla metin olarak.
func _primary(player: int, mode: PlayerControls.Mode) -> Array[String]:
	var controls := PlayerControls.defaults(player)
	var texts: Array[String] = []
	for action in PlayerControls.actions(mode):
		texts.append(Binding.to_text(controls.get_binding(mode, action, 0)))
		assert_eq(controls.get_binding(mode, action, 1), Binding.NONE, "ikincil boş")
	return texts


func test_classic_defaults_for_four_players() -> void:
	# Sıra: ileri, geri, sol, sağ, ateş.
	assert_eq(_primary(0, CLASSIC), ["key:W", "key:S", "key:A", "key:D", "key:Q"])
	assert_eq(
		_primary(1, CLASSIC), ["key:Up", "key:Down", "key:Left", "key:Right", "key:Shift:right"]
	)
	assert_eq(_primary(2, CLASSIC), ["key:I", "key:K", "key:J", "key:L", "key:O"])
	assert_eq(_primary(3, CLASSIC), ["key:Kp 8", "key:Kp 5", "key:Kp 4", "key:Kp 6", "key:Kp 0"])


func test_direction_and_mouse_defaults_reuse_the_same_physical_keys() -> void:
	# Sıra: kuzey, güney, doğu, batı, ateş.
	assert_eq(_primary(0, DIRECTION), ["key:W", "key:S", "key:D", "key:A", "key:Q"])
	assert_eq(_primary(0, MOUSE), ["key:W", "key:S", "key:D", "key:A", "mouse:1"])


func test_text_form_round_trips() -> void:
	for text: String in [
		"key:W",
		"key:Shift:right",
		"key:Shift:left",
		"key:Kp 8",
		"mouse:1",
		"mouse:2",
		"pad:0:b0",
		"pad:3:b11",
		"pad:0:a5+",
		"pad:1:a1-",
	]:
		var id := Binding.from_text(text)
		assert_ne(id, Binding.NONE, text)
		assert_eq(Binding.to_text(id), text)


func test_invalid_text_is_rejected() -> void:
	for text: String in [
		"",
		"W",
		"key:",
		"key:NoSuchKey",
		"key:W:up",
		"mouse:0",
		"mouse:x",
		"pad:0",
		"pad:a:b1",
		"pad:0:z1",
		"pad:0:a1",
		"pad:99:b0",
	]:
		assert_eq(Binding.from_text(text), Binding.NONE, "'%s'" % text)
	assert_eq(Binding.to_text(Binding.NONE), "")


func test_each_mode_keeps_its_own_bindings() -> void:
	var controls := PlayerControls.defaults(0)
	controls.set_binding(CLASSIC, "fire", 0, Binding.key(KEY_SPACE))
	controls.mode = DIRECTION
	assert_eq(Binding.to_text(controls.get_binding(DIRECTION, "fire", 0)), "key:Q")
	controls.mode = CLASSIC
	assert_eq(Binding.to_text(controls.get_binding(CLASSIC, "fire", 0)), "key:Space")


func test_secondary_binding_drives_too_and_physical_keys_are_used() -> void:
	var router := _router([CLASSIC])
	router.players[0].set_binding(CLASSIC, "forward", 1, Binding.key(KEY_SPACE))
	router.handle_event(_key(KEY_SPACE, true))
	assert_eq(router.sample()[0].thrust, 1)
	# Mantıksal tuş farklı olsa da fiziksel konum sayılır (Türkçe Q / AZERTY).
	var azerty := _key(KEY_W, true)
	azerty.keycode = KEY_Z
	router.handle_event(_key(KEY_SPACE, false))
	router.handle_event(azerty)
	assert_eq(router.sample()[0].thrust, 1)


func test_rebound_key_stops_working_on_the_old_key() -> void:
	var router := _router([CLASSIC])
	router.players[0].set_binding(CLASSIC, "fire", 0, Binding.key(KEY_SPACE))
	router.handle_event(_key(KEY_Q, true))
	assert_false(router.sample()[0].fire)
	router.handle_event(_key(KEY_SPACE, true))
	assert_true(router.sample()[0].fire_pressed)
