extends InputTestBase
## T-042: oyun kolu (CONTROLS §3): 3 modda eşleme, ölü bölge 0.25, tak-çıkar.

const CLASSIC := PlayerControls.Mode.CLASSIC
const DIRECTION := PlayerControls.Mode.DIRECTION
const MOUSE := PlayerControls.Mode.MOUSE


func _button(device: int, button: JoyButton, down: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = down
	return event


func _axis(device: int, axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	return event


## Tek oyunculu, 0 numaralı kol bağlı yönlendirici.
func _padded(mode: PlayerControls.Mode) -> InputRouter:
	var router := _router([mode])
	router.assign_pads(PackedInt32Array([0]))
	return router


func _stick(router: InputRouter, x: float, y: float) -> InputFrame:
	router.handle_event(_axis(0, JOY_AXIS_LEFT_X, x))
	router.handle_event(_axis(0, JOY_AXIS_LEFT_Y, y))
	return router.sample()[0]


func test_classic_left_stick_turns_and_drives() -> void:
	var router := _padded(CLASSIC)
	var frame := _stick(router, -0.8, -0.9)
	assert_eq([frame.turn, frame.thrust], [-1, 1], "çubuk sol-yukarı = sola dön, ileri")
	frame = _stick(router, 0.6, 0.7)
	assert_eq([frame.turn, frame.thrust], [1, -1])


func test_dead_zone_is_a_quarter() -> void:
	var router := _padded(CLASSIC)
	var inside := _stick(router, 0.24, -0.24)
	assert_eq([inside.turn, inside.thrust], [0, 0])
	var outside := _stick(router, 0.26, -0.26)
	assert_eq([outside.turn, outside.thrust], [1, 1])
	var compass := _padded(DIRECTION)
	var small := _stick(compass, 0.17, 0.17)
	assert_eq([small.move_x, small.move_y], [0, 0], "yön modunda dairesel ölü bölge")


func test_direction_stick_picks_one_of_eight_headings() -> void:
	var router := _padded(DIRECTION)
	for step in 8:
		var angle := step * PI / 4.0 + 0.2  # sektörün içinde kalacak sapma
		var frame := _stick(router, cos(angle), sin(angle))
		var got := atan2(frame.move_y, frame.move_x)
		assert_almost_eq(angle_difference(got, step * PI / 4.0), 0.0, 1e-9, "sektör %d" % step)


func test_dpad_works_in_classic_and_direction() -> void:
	var classic := _padded(CLASSIC)
	classic.handle_event(_button(0, JOY_BUTTON_DPAD_UP, true))
	classic.handle_event(_button(0, JOY_BUTTON_DPAD_RIGHT, true))
	var frame := classic.sample()[0]
	assert_eq([frame.thrust, frame.turn], [1, 1])
	var compass := _padded(DIRECTION)
	compass.handle_event(_button(0, JOY_BUTTON_DPAD_DOWN, true))
	compass.handle_event(_button(0, JOY_BUTTON_DPAD_LEFT, true))
	var moved := compass.sample()[0]
	assert_eq([moved.move_x, moved.move_y], [-1, 1])


func test_a_button_and_right_trigger_fire_once_per_press() -> void:
	var router := _padded(CLASSIC)
	router.handle_event(_button(0, JOY_BUTTON_A, true))
	assert_true(router.sample()[0].fire_pressed)
	assert_false(router.sample()[0].fire_pressed)
	router.handle_event(_button(0, JOY_BUTTON_A, false))
	router.handle_event(_axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.9))
	assert_true(router.sample()[0].fire_pressed)
	# Tetik basılıyken eksen titreşimi yeni basış sayılmaz.
	router.handle_event(_axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.95))
	var held := router.sample()[0]
	assert_false(held.fire_pressed)
	assert_true(held.fire)
	router.handle_event(_axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.0))
	assert_false(router.sample()[0].fire)


func test_mouse_mode_aims_with_the_right_stick_and_holds_the_aim() -> void:
	var router := _padded(MOUSE)
	router.handle_event(_axis(0, JOY_AXIS_RIGHT_X, 0.0))
	router.handle_event(_axis(0, JOY_AXIS_RIGHT_Y, -1.0))
	var frame := _stick(router, 1.0, 0.0)
	assert_almost_eq(frame.aim_angle, -PI / 2.0, TAU / 65536.0)
	assert_eq([frame.move_x, frame.move_y], [1, 0], "sol çubuk hareket")
	router.handle_event(_axis(0, JOY_AXIS_RIGHT_Y, 0.0))
	assert_almost_eq(router.sample()[0].aim_angle, -PI / 2.0, 1e-3, "çubuk bırakılınca korunur")


func test_explicit_pad_binding_works() -> void:
	var router := _padded(CLASSIC)
	router.players[0].set_binding(CLASSIC, "fire", 1, Binding.pad_button(0, JOY_BUTTON_X))
	router.handle_event(_button(0, JOY_BUTTON_X, true))
	assert_true(router.sample()[0].fire_pressed)


func test_one_pad_for_two_players_goes_to_player_two() -> void:
	var router := _router([CLASSIC, CLASSIC])
	router.assign_pads(PackedInt32Array([0]))
	assert_eq([router.pad_of(0), router.pad_of(1)], [-1, 0], "1. oyuncu klavyede kalır")
	router.handle_event(_button(0, JOY_BUTTON_A, true))
	var frames := router.sample()
	assert_eq([frames[0].fire, frames[1].fire], [false, true])


func test_enough_pads_follow_player_order_and_hotplug_fills_free_players() -> void:
	var router := _router([CLASSIC, CLASSIC])
	router.assign_pads(PackedInt32Array([0, 1]))
	assert_eq([router.pad_of(0), router.pad_of(1)], [0, 1])
	var late := _router([CLASSIC, CLASSIC, CLASSIC])
	assert_eq(late.pad_connected(5), 2, "sonradan takılan: sıradaki en sondaki boş oyuncu")
	assert_eq(late.pad_connected(6), 1)
	assert_eq(late.pad_of(2), 5, "takılı olanın yeri değişmez")


func test_player_set_to_no_gamepad_never_gets_one() -> void:
	var router := _router([CLASSIC, CLASSIC])
	router.players[1].gamepad = PlayerControls.PAD_NONE
	router.assign_pads(PackedInt32Array([0]))
	assert_eq([router.pad_of(0), router.pad_of(1)], [0, -1])


func test_unplugging_releases_input_and_replugging_restores_the_player() -> void:
	var router := _router([CLASSIC, CLASSIC])
	router.assign_pads(PackedInt32Array([3]))
	router.handle_event(_button(3, JOY_BUTTON_DPAD_UP, true))
	router.handle_event(_axis(3, JOY_AXIS_LEFT_X, 1.0))
	assert_eq(router.pad_disconnected(3), 1)
	var frame := router.sample()[1]
	assert_eq([frame.thrust, frame.turn], [0, 0], "takılı girdi kalmaz")
	assert_eq(router.pad_disconnected(9), -1, "kimsenin olmayan kol")
	assert_eq(router.pad_connected(3), 1, "aynı oyuncuya döner")


func test_pad_player_in_mouse_mode_does_not_take_the_mouse() -> void:
	var router := _router([MOUSE, MOUSE])
	assert_eq(router.mouse_player, 0)
	router.players[0].gamepad = 0
	router.players[1].gamepad = PlayerControls.PAD_NONE
	router.assign_pads(PackedInt32Array([0]))
	assert_eq(router.mouse_player, 1, "kolu olan fareye ihtiyaç duymaz")
	assert_eq(router.players[0].mode, MOUSE, "mod değiştirilmez")
