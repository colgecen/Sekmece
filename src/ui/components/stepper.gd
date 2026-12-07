class_name Stepper
extends HBoxContainer
## "-" değer "+". Odaklanınca sol / sağ değiştirir (UI §3).

signal changed(value: int)

var minimum: int = 0
var maximum: int = 10
var value: int = 0

var _label: Label = Label.new()


func _init(low: int, high: int, initial: int) -> void:
	minimum = low
	maximum = high
	focus_mode = Control.FOCUS_ALL
	add_theme_constant_override("separation", int(Tokens.SPACE_S))
	_add_button(-1)
	_label.custom_minimum_size = Vector2(48, Tokens.CONTROL_HEIGHT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", Tokens.FONT_HEADING)
	add_child(_label)
	_add_button(1)
	focus_entered.connect(_refresh)
	focus_exited.connect(_refresh)
	value = clampi(initial, minimum, maximum)
	_refresh()


func set_value(new_value: int) -> void:
	var clamped := clampi(new_value, minimum, maximum)
	if clamped == value:
		return
	value = clamped
	_refresh()
	changed.emit(value)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		set_value(value - 1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		set_value(value + 1)
		accept_event()


func _add_button(direction: int) -> void:
	var step := Button.new()
	# Eksi için gerçek eksi işareti: yazı tipinde var ve artıyla aynı genişlikte.
	step.text = "+" if direction > 0 else "−"
	step.focus_mode = Control.FOCUS_NONE
	step.custom_minimum_size = Vector2(Tokens.CONTROL_HEIGHT, Tokens.CONTROL_HEIGHT)
	step.pressed.connect(func() -> void: set_value(value + direction))
	add_child(step)


func _refresh() -> void:
	_label.text = str(value)
	var color := Tokens.ACCENT if has_focus() else Tokens.TEXT
	_label.add_theme_color_override("font_color", color)
