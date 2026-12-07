class_name ColorChooser
extends VBoxContainer
## 12 palet karesi + "Özel" (HSV kaydırıcıları). Seçili karede 2 px açık çerçeve (UI §3).

signal color_chosen(color: Color)

const SWATCH: float = 28.0

var color: Color = TankPalette.COLORS[0]
var custom_button: Button
var custom_panel: VBoxContainer

var _swatches: Array[Button] = []
var _sliders: Array[HSlider] = []
var _warning: Label


func _init() -> void:
	add_theme_constant_override("separation", int(Tokens.SPACE_S))
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 4)
	add_child(strip)
	for i in TankPalette.COLORS.size():
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(SWATCH, SWATCH)
		swatch.pressed.connect(_pick.bind(TankPalette.COLORS[i]))
		strip.add_child(swatch)
		_swatches.append(swatch)
	custom_button = Button.new()
	custom_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	custom_button.text = tr("setup.size.custom")
	custom_button.toggle_mode = true
	custom_button.theme_type_variation = UiTheme.SEGMENT
	custom_button.pressed.connect(_toggle_custom)
	strip.add_child(custom_button)
	_build_custom()
	_paint()


func set_color(new_color: Color) -> void:
	color = new_color
	var hsv: Array[float] = [color.h, color.s, color.v]
	for i in 3:
		_sliders[i].set_value_no_signal(hsv[i])
	_paint()


func set_hsv(h: float, s: float, v: float) -> void:
	_pick(ColorRules.clamp_custom(Color.from_hsv(h, s, v)))


func swatches() -> Array[Button]:
	return _swatches


## Seçili palet karesi; özel renkte -1.
func selected_swatch() -> int:
	return TankPalette.COLORS.find(color)


func warning_text() -> String:
	return _warning.text


func _pick(new_color: Color) -> void:
	set_color(new_color)
	color_chosen.emit(color)


func _toggle_custom() -> void:
	custom_panel.visible = not custom_panel.visible
	custom_button.set_pressed_no_signal(custom_panel.visible)


func _build_custom() -> void:
	custom_panel = VBoxContainer.new()
	custom_panel.visible = false
	add_child(custom_panel)
	for i in 3:
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.01
		slider.custom_minimum_size = Vector2(240, 16)
		slider.value_changed.connect(
			func(_value: float) -> void:
				set_hsv(_sliders[0].value, _sliders[1].value, _sliders[2].value)
		)
		custom_panel.add_child(slider)
		_sliders.append(slider)
	_warning = Label.new()
	_warning.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_warning.add_theme_font_size_override("font_size", Tokens.FONT_SMALL)
	_warning.add_theme_color_override("font_color", Tokens.TEXT_MUTED)
	add_child(_warning)


func _paint() -> void:
	for i in _swatches.size():
		var fill := TankPalette.COLORS[i]
		var chosen := fill == color
		var box := UiTheme.box(fill, Tokens.TEXT, Tokens.FOCUS_W if chosen else 0)
		for state in ["normal", "hover", "pressed"]:
			_swatches[i].add_theme_stylebox_override(state, box)
	_warning.text = tr("setup.color_washed") if ColorRules.is_washed_out(color) else ""
