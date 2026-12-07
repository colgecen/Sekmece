class_name PauseMenu
extends UiScreen
## Duraklatma paneli (UI §4.4): karartılmış oyun üstünde sola hizalı liste.

signal resumed
signal settings_requested
signal menu_requested

const WIDTH: float = 280.0

var _resume: Button


func _init(owner_app: App) -> void:
	super(owner_app)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, Tokens.DIM)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var list := column()
	list.position = Vector2(Tokens.SPACE_XL * 2.0, Tokens.SPACE_XL * 3.0)
	add_child(list)
	list.add_child(label(tr("pause.title"), Tokens.FONT_TITLE))
	_resume = _entry(list, "pause.resume", resumed.emit)
	_entry(list, "menu.settings", settings_requested.emit)
	_entry(list, "pause.menu", menu_requested.emit)


func _ready() -> void:
	_resume.grab_focus()


func back() -> void:
	resumed.emit()


func _unhandled_input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		resumed.emit()
		return
	super(event)


func _entry(list: VBoxContainer, key: String, action: Callable) -> Button:
	var entry := button(tr(key), UiTheme.MENU)
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.custom_minimum_size.x = WIDTH
	entry.pressed.connect(func() -> void: action.call())
	list.add_child(entry)
	return entry
