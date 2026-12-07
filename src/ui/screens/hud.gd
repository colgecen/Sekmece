class_name Hud
extends CanvasLayer
## Üstte ince skor şeridi (UI §4.4): renk kutusu + skor, ortada tur ve hedef.
## Maç sonu ekranı T-058'de gelir; şimdilik tek satırlık sonuç gösterir.

var _scores: Array[Label] = []
var _row: HBoxContainer
var _round: Label
var _goal: Label
var _banner: Label


func _init() -> void:
	var strip := ColorRect.new()
	strip.color = Tokens.SURFACE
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
	_banner = _label(32, Tokens.TEXT)
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.visible = false
	add_child(_banner)


func setup(player_count: int, target: int) -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	_scores.clear()
	for i in player_count:
		var box := ColorRect.new()
		box.color = TankPalette.default_for(i)
		box.custom_minimum_size = Vector2(12, 12)
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_row.add_child(box)
		var score := _label(20, Tokens.TEXT)
		score.text = "0"
		score.custom_minimum_size.x = 40.0
		_row.add_child(score)
		_scores.append(score)
	_goal.text = tr("hud.goal") % target
	_banner.text = ""
	_banner.visible = false


func show_round(number: int) -> void:
	_round.text = tr("hud.round") % number


func show_scores(scores: PackedInt32Array) -> void:
	for i in _scores.size():
		_scores[i].text = str(scores[i])


func show_winner(player_index: int) -> void:
	var name_text := tr("setup.player") % (player_index + 1)
	_banner.text = tr("hud.match_won") % name_text
	_banner.visible = true
	_goal.text = tr("hud.restart_hint")


func score_text(player_index: int) -> String:
	return _scores[player_index].text


func round_text() -> String:
	return _round.text


func goal_text() -> String:
	return _goal.text


func banner_text() -> String:
	return _banner.text


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	# Metinler koddan tr() ile gelir; otomatik çeviri ikinci kez uygulanmasın.
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
