class_name Toggle
extends Button
## 36x20 anahtar; açıkken vurgu rengi (UI §3).

signal switched(on: bool)

const TRACK := Vector2(36, 20)
const KNOB: float = 14.0


func _init(initial: bool) -> void:
	toggle_mode = true
	set_pressed_no_signal(initial)
	custom_minimum_size = Vector2(TRACK.x + 8.0, Tokens.CONTROL_HEIGHT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	toggled.connect(func(on: bool) -> void: switched.emit(on))


func set_on(on: bool) -> void:
	button_pressed = on


func _draw() -> void:
	var origin := (size - TRACK) / 2.0
	var track := UiTheme.box(
		Tokens.ACCENT if button_pressed else Tokens.SURFACE_2, Tokens.BORDER, Tokens.BORDER_W
	)
	draw_style_box(track, Rect2(origin, TRACK))
	var x := TRACK.x - KNOB - 3.0 if button_pressed else 3.0
	var knob := Rect2(origin + Vector2(x, 3.0), Vector2(KNOB, KNOB))
	draw_rect(knob, Tokens.BG if button_pressed else Tokens.TEXT_MUTED)
