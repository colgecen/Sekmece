class_name Hud
extends CanvasLayer
## Üstte ince skor şeridi (UI §4.4): renk kutusu + skor, ortada tur ve hedef.

var _scores: Array[Label] = []
var _strip: ColorRect
var _row: HBoxContainer
var _round: Label
var _goal: Label
var _notice: Label
var _notice_left: float = 0.0


func _init() -> void:
	var strip := ColorRect.new()
	_strip = strip
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	strip.offset_bottom = Tokens.HUD_HEIGHT
	add_child(strip)
	_row = HBoxContainer.new()
	_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_row.offset_left = Tokens.SPACE_M
	_row.add_theme_constant_override("separation", int(Tokens.SPACE_S))
	strip.add_child(_row)
	var centre := HBoxContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", int(Tokens.SPACE_L))
	strip.add_child(centre)
	_round = _label(16, Tokens.TEXT)
	centre.add_child(_round)
	_goal = _label(14, Tokens.TEXT_MUTED)
	centre.add_child(_goal)
	_notice = _label(16, Tokens.TEXT)
	_notice.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_notice.offset_top = -Tokens.HUD_HEIGHT
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_constant_override("outline_size", 6)
	add_child(_notice)
	restyle()


## Renkleri geçerli temadan alır (tema maç sırasında değişebilir).
func restyle() -> void:
	_strip.color = Tokens.SURFACE
	_round.add_theme_color_override("font_color", Tokens.TEXT)
	_goal.add_theme_color_override("font_color", Tokens.TEXT_MUTED)
	_notice.add_theme_color_override("font_color", Tokens.TEXT)
	_notice.add_theme_color_override("font_outline_color", Tokens.BG)


func strip_color() -> Color:
	return _strip.color


## Altta kısa bildirim; `seconds` INF ise yenisi gelene kadar kalır.
func show_notice(message: String, seconds: float) -> void:
	_notice.text = message
	_notice_left = seconds


func refresh(delta: float) -> void:
	if _notice_left <= 0.0:
		return
	_notice_left -= delta
	if _notice_left <= 0.0:
		_notice.text = ""


func notice_text() -> String:
	return _notice.text


## `colors`: tank sırasıyla renkler.
func setup(colors: Array[Color], target: int) -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	_scores.clear()
	for tank_color in colors:
		var box := ColorRect.new()
		box.color = tank_color
		box.custom_minimum_size = Vector2(12, 12)
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_row.add_child(box)
		var score := _label(20, Tokens.TEXT)
		score.text = "0"
		score.custom_minimum_size.x = 40.0
		_row.add_child(score)
		_scores.append(score)
	_goal.text = "" if colors.is_empty() else tr("hud.goal") % target


func show_round(number: int) -> void:
	_round.text = tr("hud.round") % number


## Tur numarası yerine sabit başlık (antrenman).
func show_title(text: String) -> void:
	_round.text = text


func show_scores(scores: PackedInt32Array) -> void:
	for i in _scores.size():
		_scores[i].text = str(scores[i])


func score_text(player_index: int) -> String:
	return _scores[player_index].text


func round_text() -> String:
	return _round.text


func goal_text() -> String:
	return _goal.text


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	# CanvasLayer tema taşımaz: tek yazı tipi her etikete verilir.
	label.add_theme_font_override("font", UiTheme.REGULAR)
	# Metinler koddan tr() ile gelir; otomatik çeviri ikinci kez uygulanmasın.
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
