class_name TankBadge
extends Node2D
## Kulenin üstünde tank numarası (1-8). Gövde ve kuleyle dönmez: hep dik okunur.

## Yazı tipi boyutu (hücre); rakam yüksekliği yaklaşık %70'idir.
const FONT_SIZE: float = 0.13
## Yazı bu çözünürlükle çizilip küçültülür (bulanık olmasın).
const SCALE_UP: float = 100.0

var text: String = ""
var ink: Color = Color.WHITE

var _font: Font = UiTheme.SEMIBOLD


func _init() -> void:
	scale = Vector2.ONE / SCALE_UP
	visible = false


func show_number(number: int, fill: Color) -> void:
	text = str(number)
	ink = TankMarks.ink_on(fill)
	queue_redraw()


func _draw() -> void:
	if text.is_empty():
		return
	var size := roundi(FONT_SIZE * SCALE_UP)
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var height := _font.get_ascent(size) * 0.7
	draw_string(
		_font, Vector2(-width / 2.0, height / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink
	)
