class_name MainMenu
extends UiScreen
## Ana ekran (UI §4.1): solda ad ve menü, sağ üstte istatistik, sağ altta sürüm ve dil.

const MENU_WIDTH: float = 280.0
## Arka plan labirenti süs değil zemin dokusudur: çok soluk.
const BACKDROP_ALPHA: float = 0.12
const BACKDROP_SEED: int = 1

var _stat_labels: Array[Label] = []
var _play: Button


func _init(owner_app: App) -> void:
	super(owner_app)
	_build_backdrop()
	_build_menu()
	_build_stats()
	_build_footer()


func _ready() -> void:
	_play.grab_focus()


func stat_values() -> Array[String]:
	var values: Array[String] = []
	for each in _stat_labels:
		values.append(each.text)
	return values


func _build_backdrop() -> void:
	var preview := MazePreview.new()
	preview.color = Color(Tokens.WALL, BACKDROP_ALPHA)
	preview.set_anchors_preset(Control.PRESET_FULL_RECT)
	var margin := Tokens.SPACE_XL
	preview.offset_left = margin
	preview.offset_top = margin
	preview.offset_right = -margin
	preview.offset_bottom = -margin
	add_child(preview)
	preview.show_map(app.config, app.config.get_int_pair("grid.size_presets.large"), BACKDROP_SEED)


func _build_menu() -> void:
	var list := column()
	list.position = Vector2(Tokens.SPACE_XL * 2.0, Tokens.SPACE_XL * 3.0)
	add_child(list)
	list.add_child(label(tr("app.name"), Tokens.FONT_TITLE))
	var gap := Control.new()
	gap.custom_minimum_size.y = Tokens.SPACE_XL
	list.add_child(gap)
	_play = _entry(list, "menu.play", func() -> void: navigate.emit(&"setup"))
	var practice := _entry(list, "menu.practice", func() -> void: pass)
	practice.disabled = true  # T-082
	practice.focus_mode = Control.FOCUS_NONE
	_entry(list, "menu.settings", func() -> void: navigate.emit(&"settings"))
	_entry(list, "menu.quit", func() -> void: app.quit())


func _entry(list: VBoxContainer, key: String, action: Callable) -> Button:
	var entry := button(tr(key), UiTheme.MENU)
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.custom_minimum_size.x = MENU_WIDTH
	entry.pressed.connect(action)
	list.add_child(entry)
	return entry


func _build_stats() -> void:
	var strip := row(Tokens.SPACE_XL)
	strip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	strip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	strip.offset_right = -Tokens.SPACE_XL
	strip.offset_top = Tokens.SPACE_XL * 3.0
	add_child(strip)
	var values: Array[int] = [app.stats.matches, app.stats.wins, app.stats.losses]
	var keys: Array[String] = ["stats.matches", "stats.wins", "stats.losses"]
	for i in keys.size():
		var cell := column(0.0)
		cell.add_child(label(tr(keys[i]), Tokens.FONT_SMALL, Tokens.TEXT_MUTED))
		var value := label(str(values[i]), Tokens.FONT_TITLE)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cell.add_child(value)
		strip.add_child(cell)
		_stat_labels.append(value)


func _build_footer() -> void:
	var footer := row(Tokens.SPACE_M)
	footer.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	footer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	footer.offset_right = -Tokens.SPACE_XL
	footer.offset_bottom = -Tokens.SPACE_L
	add_child(footer)
	var version: String = ProjectSettings.get_setting("application/config/version")
	var version_label := label("v%s" % version, Tokens.FONT_SMALL, Tokens.TEXT_MUTED)
	version_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(version_label)
	var language := button(tr("lang." + app.settings.language))
	language.tooltip_text = tr("settings.language")
	language.pressed.connect(func() -> void: app.cycle_language())
	footer.add_child(language)
