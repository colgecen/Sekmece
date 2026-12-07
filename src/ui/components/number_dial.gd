class_name NumberDial
extends HBoxContainer
## "Kasa şifresi" çarkı (UI §5). Mantık DialModel'dedir, burası çizer ve girdiyi çevirir.
## Klavye / kol: sol-sağ hane seçer, yukarı-aşağı değiştirir, rakam yazar.
## Fare: oklar (basılı tutunca tekrar) ve tekerlek.

signal value_changed(value: int)

const REPEAT_DELAY: float = 0.4
const REPEAT_EVERY: float = 0.08

## Seçili hane (0 binler).
var cursor: int = DialModel.DIGITS - 1

var _model: DialModel
var _digits: Array[Label] = []
var _held_index: int = -1
var _held_direction: int = 0
var _held_time: float = 0.0


func _init(low: int, high: int) -> void:
	_model = DialModel.new(low, high)
	focus_mode = Control.FOCUS_ALL
	add_theme_constant_override("separation", int(Tokens.SPACE_S))
	for i in DialModel.DIGITS:
		add_child(_build_digit(i))
	focus_entered.connect(_refresh)
	focus_exited.connect(_refresh)
	set_process(false)
	_refresh()


func value() -> int:
	return _model.value


func set_value(new_value: int) -> void:
	var before := _model.value
	_model.value = new_value
	_refresh()
	if _model.value != before:
		value_changed.emit(_model.value)


func press_arrow(index: int, direction: int) -> void:
	_held_index = index
	_held_direction = direction
	_held_time = 0.0
	cursor = index
	_turn(index, direction)
	set_process(true)


func release_arrow() -> void:
	_held_index = -1
	set_process(false)


## Ok basılı tutulurken geçen süre kadar tekrar uygular.
func hold_for(seconds: float) -> void:
	if _held_index < 0:
		return
	var before := _repeats(_held_time)
	_held_time += seconds
	for i in _repeats(_held_time) - before:
		_turn(_held_index, _held_direction)


func wheel_on(index: int, event: InputEventMouseButton) -> void:
	if not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		cursor = index
		_turn(index, 1)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		cursor = index
		_turn(index, -1)


## Girdiyi işler; işlemediyse false döner (odak dışarı geçebilsin).
func handle(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_up", true):
		_turn(cursor, 1)
	elif event.is_action_pressed("ui_down", true):
		_turn(cursor, -1)
	elif event.is_action_pressed("ui_left", true) and cursor > 0:
		cursor -= 1
		_refresh()
	elif event.is_action_pressed("ui_right", true) and cursor < DialModel.DIGITS - 1:
		cursor += 1
		_refresh()
	elif event is InputEventKey and event.pressed and _typed_digit(event) >= 0:
		_type(_typed_digit(event))
	else:
		return false
	return true


func _gui_input(event: InputEvent) -> void:
	if handle(event):
		accept_event()


func _process(delta: float) -> void:
	hold_for(delta)


static func _repeats(held: float) -> int:
	return 0 if held < REPEAT_DELAY else 1 + int((held - REPEAT_DELAY) / REPEAT_EVERY)


static func _typed_digit(event: InputEventKey) -> int:
	var code := event.keycode
	if code >= KEY_0 and code <= KEY_9:
		return code - KEY_0
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		return code - KEY_KP_0
	return -1


func _turn(index: int, direction: int) -> void:
	var before := _model.value
	_model.turn(index, direction)
	_changed(before)


func _type(digit: int) -> void:
	var before := _model.value
	_model.type(cursor, digit)
	cursor = mini(cursor + 1, DialModel.DIGITS - 1)
	_changed(before)


func _changed(before: int) -> void:
	_refresh()
	if _model.value != before:
		value_changed.emit(_model.value)


func _refresh() -> void:
	for i in _digits.size():
		_digits[i].text = str(_model.digit(i))
		var selected := has_focus() and i == cursor
		var color := Tokens.ACCENT if selected else Tokens.TEXT
		_digits[i].add_theme_color_override("font_color", color)


func _build_digit(index: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	var up := ArrowButton.new(1)
	var down := ArrowButton.new(-1)
	var digit := Label.new()
	digit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	digit.mouse_filter = Control.MOUSE_FILTER_STOP
	digit.add_theme_font_size_override("font_size", Tokens.FONT_TITLE)
	digit.add_theme_font_override("font", UiTheme.SEMIBOLD)
	digit.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseButton:
				wheel_on(index, event)
	)
	for arrow: ArrowButton in [up, down]:
		var direction := arrow.direction
		arrow.button_down.connect(func() -> void: press_arrow(index, direction))
		arrow.button_up.connect(release_arrow)
	column.add_child(up)
	column.add_child(digit)
	column.add_child(down)
	_digits.append(digit)
	return column
