extends InputTestBase
## U-DIAL-1: sayı çarkı aritmetiği (1-1000, hane taşması) ve bileşenin girdileri (UI §5).


func _model(value: int = 10) -> DialModel:
	var model := DialModel.new(1, 1000)
	model.value = value
	return model


func test_value_is_clamped_to_the_limits() -> void:
	assert_eq(_model(0).value, 1)
	assert_eq(_model(-50).value, 1)
	assert_eq(_model(1001).value, 1000)
	assert_eq(_model(999999).value, 1000)


func test_digits_are_read_most_significant_first() -> void:
	var model := _model(207)
	assert_eq([model.digit(0), model.digit(1), model.digit(2), model.digit(3)], [0, 2, 0, 7])


func test_each_digit_turns_on_its_own_without_carry() -> void:
	var model := _model(199)
	model.turn(3, 1)
	assert_eq(model.value, 190, "birler 9 -> 0, onlara elde yok")
	model.turn(3, -1)
	assert_eq(model.value, 199)
	model.turn(1, -1)
	assert_eq(model.value, 99)


func test_results_outside_the_limits_are_squeezed() -> void:
	var low := _model(1)
	low.turn(3, -1)
	assert_eq(low.value, 1, "0000 olmaz")
	var high := _model(10)
	high.turn(0, 1)
	assert_eq(high.value, 1000, "1010 olmaz")
	high.turn(0, 1)
	assert_eq(high.value, 1000, "2000 sıkıştırılır")
	high.turn(0, -1)
	assert_eq(high.value, 1, "binler 0: 0000 -> 1")


func test_typing_digits_builds_the_number() -> void:
	for target: int in [1, 5, 10, 20, 200, 500, 999, 1000]:
		var model := _model(1000 if target < 1000 else 7)
		var text := "%04d" % target
		for i in 4:
			model.type(i, text[i].to_int())
		assert_eq(model.value, target, text)


func test_presets_are_recognised() -> void:
	var model := _model(20)
	assert_eq(model.matching_preset([5, 10, 20]), 2)
	model.turn(3, 1)
	assert_eq(model.matching_preset([5, 10, 20]), -1)


func _dial() -> NumberDial:
	var dial: NumberDial = add_child_autofree(NumberDial.new(1, 1000))
	dial.set_value(10)
	dial.grab_focus()
	return dial


func _action(name_text: String) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name_text
	event.pressed = true
	return event


func test_keyboard_selects_digits_and_changes_them() -> void:
	var dial := _dial()
	watch_signals(dial)
	assert_eq(dial.cursor, 3, "odakta birler hanesi")
	dial.handle(_action("ui_up"))
	assert_eq(dial.value(), 11)
	dial.handle(_action("ui_left"))
	dial.handle(_action("ui_up"))
	assert_eq(dial.value(), 21)
	assert_signal_emit_count(dial, "value_changed", 2)


func test_leaving_the_ends_hands_focus_on() -> void:
	var dial := _dial()
	assert_false(dial.handle(_action("ui_right")), "son haneden sağa: olay dışarı bırakılır")
	dial.cursor = 0
	assert_false(dial.handle(_action("ui_left")))


func test_number_keys_type_and_advance() -> void:
	var dial := _dial()
	dial.cursor = 0
	for code: Key in [KEY_0, KEY_2, KEY_KP_5, KEY_0]:
		var event := _key(code, true)
		event.keycode = code
		dial.handle(event)
	assert_eq(dial.value(), 250)


func test_holding_an_arrow_repeats_after_a_delay() -> void:
	var dial := _dial()
	dial.set_process(false)
	dial.press_arrow(3, 1)
	assert_eq(dial.value(), 11, "ilk adım hemen")
	dial.hold_for(0.39)
	assert_eq(dial.value(), 11, "400 ms'den önce tekrar yok")
	dial.hold_for(0.02)
	assert_eq(dial.value(), 12)
	dial.hold_for(0.16)
	assert_eq(dial.value(), 14, "80 ms'de bir")
	dial.release_arrow()
	dial.hold_for(1.0)
	assert_eq(dial.value(), 14)


func test_mouse_wheel_turns_the_digit_under_the_pointer() -> void:
	var dial := _dial()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	dial.wheel_on(2, wheel)
	assert_eq(dial.value(), 20)
