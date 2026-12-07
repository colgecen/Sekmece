class_name UiScreen
extends Control
## Tam ekran arayüz ekranlarının tabanı. Gezinti isteklerini App'e sinyalle bildirir.

## `target`: gidilecek ekran adı (App.show_screen).
signal navigate(target: StringName)

var app: App


func _init(owner_app: App) -> void:
	app = owner_app
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Esc / B: bir önceki ekran. Ana ekranda bir şey yapmaz.
func back() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()


## Sola hizalı, belirteç aralıklı dikey liste.
func column(spacing: float = Tokens.SPACE_S) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(spacing))
	return box


func row(spacing: float = Tokens.SPACE_S) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", int(spacing))
	return box


## Metin zaten çevrilmiş verilir.
func label(text: String, size: int = Tokens.FONT_BODY, color: Color = Tokens.TEXT) -> Label:
	var node := Label.new()
	node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	if size >= Tokens.FONT_HEADING:
		node.add_theme_font_override("font", UiTheme.SEMIBOLD)
	return node


func button(text: String, variation: StringName = &"") -> Button:
	var node := Button.new()
	node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	node.text = text
	node.theme_type_variation = variation
	node.custom_minimum_size.y = Tokens.CONTROL_HEIGHT
	return node
