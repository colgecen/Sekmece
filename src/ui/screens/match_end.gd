class_name MatchEnd
extends UiScreen
## Maç sonu (SPEC §5, UI §4.5): solda her zaman Oyuncu 1, sağda diğerleri skora göre.
## Gecikmesiz: karartma en çok 100 ms, girdi hemen etkin.

signal again_requested
signal menu_requested
signal watch_requested

const FADE_SECONDS: float = 0.1
const COLUMN_WIDTH: float = 360.0
## Arkadaki duvar çizgileri yazıya karışmasın diye zemin renginde kontur (px).
const TEXT_OUTLINE: int = 8

var _dim: ColorRect
var _verdict: Label
var _own_name: Label
var _own_score: Label
var _others: Array[Array] = []
var _again: Button
var _extra: VBoxContainer
var _page: VBoxContainer
var _has_replay: bool = false


func _init(owner_app: App, game: GameRoot) -> void:
	super(owner_app)
	_has_replay = game.last_replay != null
	_dim = ColorRect.new()
	_dim.color = Color(Tokens.dim_color(), 0.0)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	var page := column(Tokens.SPACE_L)
	page.position = Vector2(Tokens.SPACE_XL * 2.0, Tokens.SPACE_XL * 3.0)
	add_child(page)
	_page = page
	var columns := row(Tokens.SPACE_XL * 2.0)
	page.add_child(columns)
	columns.add_child(_own_column(game))
	columns.add_child(_others_column(game))
	_extra = column(4.0)
	page.add_child(_extra)
	page.add_child(_buttons())


func _ready() -> void:
	for each in find_children("*", "Label", true, false):
		_outline(each)
	_again.grab_focus()
	_page.minimum_size_changed.connect(_place_page)
	resized.connect(_place_page)
	_place_page()
	create_tween().tween_property(_dim, "color:a", Tokens.dim_color().a, FADE_SECONDS)


## Alçak ekranda (büyük arayüz ölçeği, 8 tank) üst boşluk daralır, düğmeler görünür kalır.
func _place_page() -> void:
	var free := size.y - _page.get_combined_minimum_size().y - Tokens.SPACE_S
	_page.position.y = clampf(free, 0.0, Tokens.SPACE_XL * 3.0)


func _outline(node: Label) -> void:
	node.add_theme_color_override("font_outline_color", Tokens.BG)
	node.add_theme_constant_override("outline_size", TEXT_OUTLINE)


## Esc / B: ana menü.
func back() -> void:
	menu_requested.emit()


## Düğmelerin üstüne ek satır (eğlenceli unvanlar).
func add_line(text: String) -> void:
	var line := label(text)
	_outline(line)
	_extra.add_child(line)


func lines() -> Array[String]:
	var texts: Array[String] = []
	for child in _extra.get_children():
		texts.append((child as Label).text)
	return texts


func verdict_text() -> String:
	return _verdict.text


func verdict_color() -> Color:
	return _verdict.get_theme_color("font_color")


func own_name() -> String:
	return _own_name.text


func own_score() -> String:
	return _own_score.text


## [ad, skor] satırları, görünen sırayla.
func other_rows() -> Array[Array]:
	return _others


func dim_alpha() -> float:
	return _dim.color.a


func _own_column(game: GameRoot) -> VBoxContainer:
	var won := game.match_state.winner == 0
	var side := column()
	side.custom_minimum_size.x = COLUMN_WIDTH
	_verdict = label(
		tr("end.victory") if won else tr("end.defeat"),
		Tokens.FONT_SCORE,
		Tokens.WIN if won else Tokens.LOSE
	)
	side.add_child(_verdict)
	var name_row := row()
	name_row.add_child(_swatch(game.tank_color(0)))
	_own_name = label(tr("end.you"), Tokens.FONT_HEADING)
	name_row.add_child(_own_name)
	side.add_child(name_row)
	_own_score = label(str(game.match_state.scores[0]), Tokens.FONT_SCORE)
	side.add_child(_own_score)
	return side


func _others_column(game: GameRoot) -> VBoxContainer:
	var side := column()
	var order: Array[int] = []
	for i in range(1, game.match_state.scores.size()):
		order.append(i)
	var scores := game.match_state.scores
	# Eşitlikte tank sırası korunur.
	order.sort_custom(
		func(a: int, b: int) -> bool:
			return scores[a] > scores[b] or (scores[a] == scores[b] and a < b)
	)
	for i in order:
		var line := row(Tokens.SPACE_M)
		var name_label := label(game.tank_name(i), Tokens.FONT_HEADING)
		name_label.custom_minimum_size.x = 180.0
		line.add_child(name_label)
		line.add_child(_swatch(game.tank_color(i)))
		var score := label(str(scores[i]), Tokens.FONT_HEADING)
		score.custom_minimum_size.x = 64.0
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(score)
		side.add_child(line)
		_others.append([name_label.text, score.text])
	return side


func _swatch(color: Color) -> ColorRect:
	var box := ColorRect.new()
	box.color = color
	box.custom_minimum_size = Vector2(16, 16)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return box


func _buttons() -> HBoxContainer:
	var line := row(Tokens.SPACE_M)
	_again = button(tr("end.again"), UiTheme.PRIMARY)
	_again.pressed.connect(again_requested.emit)
	line.add_child(_again)
	var watch := button(tr("end.watch"))
	watch.pressed.connect(watch_requested.emit)
	# Kayıt yoksa (olmamalı) düğme sönük kalır ve gezintide atlanır.
	if not _has_replay:
		watch.disabled = true
		watch.focus_mode = Control.FOCUS_NONE
	line.add_child(watch)
	var menu := button(tr("end.menu"))
	menu.pressed.connect(menu_requested.emit)
	line.add_child(menu)
	return line
