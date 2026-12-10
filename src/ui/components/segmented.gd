class_name Segmented
extends HBoxContainer
## 2-5 seçenek yan yana; seçili olan vurgu dolgulu (UI §3).

signal changed(index: int)

var selected: int = -1
var _buttons: Array[Button] = []


## `labels` çevrilmiş metinlerdir.
func _init(
	labels: Array[String], initial: int = 0, variation: StringName = UiTheme.SEGMENT
) -> void:
	add_theme_constant_override("separation", 4)
	for i in labels.size():
		var option := Button.new()
		option.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		option.text = labels[i]
		option.toggle_mode = true
		option.theme_type_variation = variation
		option.custom_minimum_size.y = Tokens.CONTROL_HEIGHT
		option.pressed.connect(choose.bind(i))
		add_child(option)
		_buttons.append(option)
	select(initial)


## Sinyalsiz seçer; -1 hiçbiri.
func select(index: int) -> void:
	selected = index
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(i == index)


## Kullanıcı seçimi: seçer ve bildirir.
func choose(index: int) -> void:
	select(index)
	changed.emit(index)


func button(index: int) -> Button:
	return _buttons[index]
