class_name SplashScreen
extends Control
## Açılış ekranı (UI §4.0): simge, ad ve tek satır tanım. Menü arkada hazırdır; bu ekran
## kısa süre sonra solar ya da ilk tuşta kapanır.

const ICON: Texture2D = preload("res://assets/icon.png")
const ICON_SIZE: float = 160.0
## Tam görünme ve solma süreleri (saniye).
const HOLD: float = 1.2
const FADE: float = 0.25

var icon: TextureRect = TextureRect.new()
var title: Label
var tagline: Label

var _age: float = 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Tokens.BG
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(Tokens.SPACE_M))
	centre.add_child(column)
	icon.texture = ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * ICON_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)
	title = _line(column, tr("app.name"), Tokens.FONT_SCORE, Tokens.TEXT, UiTheme.SEMIBOLD)
	tagline = _line(
		column, tr("splash.tagline"), Tokens.FONT_HEADING, Tokens.TEXT_MUTED, UiTheme.REGULAR
	)


func _line(parent: Control, text: String, size: int, color: Color, font: Font) -> Label:
	var node := Label.new()
	node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	node.text = text
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font", font)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	parent.add_child(node)
	return node


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_age += delta
	modulate.a = clampf((HOLD + FADE - _age) / FADE, 0.0, 1.0)
	if _age >= HOLD + FADE:
		queue_free()


## Tuş, fare düğmesi ya da kol düğmesi geçer; basış menüye ulaşmaz.
func _input(event: InputEvent) -> void:
	var pressable := (
		event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton
	)
	if pressable and event.is_pressed() and not is_queued_for_deletion():
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		queue_free()
