class_name SettingsScreen
extends UiScreen
## Ayarlar (UI §4.3) ve tuş atama (CONTROLS §4). Her değişiklik anında kaydedilir.
## Ana menüden ya da duraklatma panelinden açılır.

## Kapatılınca (Geri / Esc).
signal closed

const TAB_KEYS: Array[String] = [
	"settings.controls",
	"settings.audio",
	"settings.video",
	"settings.access",
	"settings.language",
	"settings.match"
]
const LABEL_WIDTH: float = 220.0
## Ortalanmış içerik sütunu (tuş tablosu sığacak kadar).
const PAGE_WIDTH: float = 700.0
const SLOT_WIDTH: float = 200.0
const CHIP: int = 12
## Eksen ataması için gereken sapma (kazara oynamayı sayma).
const AXIS_CAPTURE: float = 0.6

var tabs: Segmented
var mode_choice: Segmented
var turn_choice: Segmented
var mouse_choice: Segmented
var language_choice: Segmented
var theme_choice: Segmented
var player_choice: Segmented
## Duraklatma panelinden açılınca oyunu örten zemin.
var backdrop: ColorRect
var frequency_choice: Segmented
var steppers: Dictionary = {}
var reset_button: Button
var conflict_panel: VBoxContainer
var toggles: Dictionary = {}
var sliders: Dictionary = {}
## Açık sekme ve oyuncu.
var tab: int = 0
var player: int = 0

var _content: VBoxContainer
var _page: VBoxContainer
var _message: Label
var _conflict_label: Label
var _bindings: Dictionary = {}
var _capture_action: String = ""
var _capture_slot: int = 0
# Çakışma penceresi açıkken bekleyen atama ve hedefi (tuş beklenmez).
var _pending: int = Binding.NONE
var _pending_action: String = ""
var _pending_slot: int = 0
var _dragging: bool = false
var _reset_armed: bool = false


func _init(owner_app: App) -> void:
	super(owner_app)
	_build_page()


func _ready() -> void:
	tabs.button(tab).grab_focus()


## Çakışma penceresi açıksa ilk Esc / B yalnız onu kapatır.
func back() -> void:
	if _pending != Binding.NONE:
		cancel_conflict()
		return
	closed.emit()
	navigate.emit(&"menu")


func show_tab(index: int) -> void:
	tab = index
	tabs.select(index)
	_fill_tab()


func is_capturing() -> bool:
	return not _capture_action.is_empty()


func binding_button(action: String, slot: int) -> Button:
	return _bindings["%s:%d" % [action, slot]]


func message_text() -> String:
	return _message.text


func conflict_text() -> String:
	return _conflict_label.text


## Yuva için tuş beklemeye başlar.
func start_capture(action: String, slot: int) -> void:
	cancel_conflict()
	_capture_action = action
	_capture_slot = slot
	_message.text = tr("bind.hint")
	binding_button(action, slot).text = tr("bind.press_key")


## Bekleme sırasında gelen girdi; atama oluşturacak bir olaysa tüketir ve true döner.
func capture_event(event: InputEvent) -> bool:
	if not is_capturing():
		return false
	var id := _binding_from(event)
	if id == Binding.NONE:
		return false
	# Kolda Esc yoktur: sabit olan Start beklemeyi iptal eder.
	if id == Binding.key(KEY_ESCAPE) or _is_pad_start(id):
		_end_capture("")
	elif id == Binding.key(KEY_DELETE):
		BindingEditor.clear(app.settings.players, player, _mode(), _capture_action, _capture_slot)
		app.save_settings()
		_end_capture("")
	else:
		_try_assign(id)
	return true


func swap_conflict() -> void:
	if _pending == Binding.NONE:
		return
	BindingEditor.swap(
		app.settings.players, player, _mode(), _pending_action, _pending_slot, _pending
	)
	app.save_settings()
	cancel_conflict()


## Pencereyi kapatır; odak hedef yuvaya döner (klavye / kol gezintisi kopmasın).
func cancel_conflict() -> void:
	var had_dialog := _pending != Binding.NONE
	_pending = Binding.NONE
	if conflict_panel != null:
		conflict_panel.visible = false
	_refresh_bindings()
	if had_dialog and is_inside_tree():
		binding_button(_pending_action, _pending_slot).grab_focus()


static func _is_pad_start(id: int) -> bool:
	return Binding.kind(id) == Binding.KIND_PAD_BUTTON and id & 0xFFFF == JOY_BUTTON_START


func _input(event: InputEvent) -> void:
	if capture_event(event):
		get_viewport().set_input_as_handled()


func _mode() -> PlayerControls.Mode:
	return app.settings.players[player].mode


func _binding_from(event: InputEvent) -> int:
	if event is InputEventKey and event.pressed and not event.echo:
		var location: KeyLocation = event.location
		return Binding.key(event.physical_keycode, location)
	if event is InputEventMouseButton and event.pressed:
		return Binding.mouse(event.button_index)
	if event is InputEventJoypadButton and event.pressed:
		return Binding.pad_button(event.device, event.button_index)
	if event is InputEventJoypadMotion and absf(event.axis_value) > AXIS_CAPTURE:
		return Binding.pad_axis(event.device, event.axis, int(signf(event.axis_value)))
	return Binding.NONE


func _try_assign(id: int) -> void:
	var result := BindingEditor.assign(
		app.settings.players, player, _mode(), _capture_action, _capture_slot, id
	)
	match result.status:
		BindingEditor.Status.OK:
			app.save_settings()
			_end_capture("")
		BindingEditor.Status.RESERVED:
			_end_capture(tr("bind.reserved"))
		BindingEditor.Status.CONFLICT:
			var holder := result.conflicts[0]
			var where := (
				"%s · %s"
				% [tr("setup.player") % (holder.player + 1), tr("action." + holder.action)]
			)
			_pending = id
			_pending_action = _capture_action
			_pending_slot = _capture_slot
			_capture_action = ""
			_conflict_label.text = tr("bind.conflict") % where
			conflict_panel.visible = true
			_refresh_bindings()
			_message.text = ""
			# Aynı olay düğmeyi hemen tetiklemesin diye odak bir sonraki karede verilir.
			conflict_panel.get_child(1).get_child(0).grab_focus.call_deferred()


func _end_capture(message: String) -> void:
	var button_to_focus := binding_button(_capture_action, _capture_slot)
	_capture_action = ""
	_message.text = message
	_refresh_bindings()
	if button_to_focus.is_inside_tree():
		button_to_focus.grab_focus()


func _refresh_bindings() -> void:
	var controls := app.settings.players[player]
	for key: String in _bindings:
		var parts := key.split(":")
		var id := controls.get_binding(controls.mode, parts[0], parts[1].to_int())
		var slot := _bindings[key] as Button
		slot.text = BindingNames.of(id)
		slot.theme_type_variation = UiTheme.EMPTY_SLOT if id == Binding.NONE else &""


func _build_page() -> void:
	_page = column(Tokens.SPACE_M)
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.anchor_left = 0.5
	_page.anchor_right = 0.5
	_page.offset_left = -PAGE_WIDTH / 2.0
	_page.offset_right = PAGE_WIDTH / 2.0
	_page.offset_top = Tokens.SPACE_M
	_page.offset_bottom = -Tokens.SPACE_M
	add_child(_page)
	_page.add_child(label(tr("settings.title"), Tokens.FONT_TITLE))
	var texts: Array[String] = []
	for key in TAB_KEYS:
		texts.append(tr(key))
	tabs = Segmented.new(texts, tab, UiTheme.TAB)
	tabs.changed.connect(show_tab)
	_page.add_child(tabs)
	var rule := ColorRect.new()
	rule.color = Tokens.BORDER
	rule.custom_minimum_size.y = Tokens.BORDER_W
	_page.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	_page.add_child(scroll)
	_content = column()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	var back_button := button(tr("setup.back"))
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.pressed.connect(back)
	_page.add_child(back_button)
	_fill_tab()


func _fill_tab() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_bindings.clear()
	toggles.clear()
	sliders.clear()
	steppers.clear()
	frequency_choice = null
	turn_choice = null
	mouse_choice = null
	language_choice = null
	theme_choice = null
	player_choice = null
	conflict_panel = null
	_capture_action = ""
	_pending = Binding.NONE
	_reset_armed = false
	match tab:
		0:
			_controls_tab()
		1:
			_slider("audio.master", 0, 100, app.settings.master_volume, "master_volume")
			_slider("audio.sfx", 0, 100, app.settings.sfx_volume, "sfx_volume")
		2:
			_theme_row()
			_toggle("video.fullscreen", "fullscreen")
			_toggle("video.vsync", "vsync")
			_slider("video.scale", 90, 150, app.settings.ui_scale, "ui_scale")
			_toggle("video.tracks", "track_trails")
		3:
			_toggle("access.shake", "screen_shake")
			_toggle("access.slowmo", "slow_motion")
			_toggle("access.contrast", "high_contrast")
			_toggle("access.numbers", "tank_numbers")
			_toggle("access.patterns", "tank_patterns")
		4:
			_language_tab()
		5:
			_match_tab()


func _line(key: String) -> HBoxContainer:
	var line := row(Tokens.SPACE_M)
	var name_label := label(tr(key), Tokens.FONT_BODY, Tokens.TEXT_MUTED)
	name_label.custom_minimum_size.x = LABEL_WIDTH
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(name_label)
	_content.add_child(line)
	return line


func _note(key: String) -> void:
	_content.add_child(label(tr(key), Tokens.FONT_SMALL, Tokens.TEXT_MUTED))


func _toggle(key: String, property: String) -> void:
	var toggle := Toggle.new(app.settings.get(property))
	toggle.switched.connect(
		func(on: bool) -> void:
			app.settings.set(property, on)
			app.save_settings()
			app.apply_video()
	)
	_line(key).add_child(toggle)
	toggles[key] = toggle


## Yüzde kaydırıcısı: `property` 0..1.5 arası oran tutar.
func _slider(key: String, low: int, high: int, ratio: float, property: String) -> void:
	var line := _line(key)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 5
	slider.value = roundf(ratio * 100.0)
	slider.custom_minimum_size = Vector2(280, 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var readout := label("%d%%" % slider.value)
	readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slider.value_changed.connect(
		func(value: float) -> void:
			readout.text = "%d%%" % value
			app.settings.set(property, value / 100.0)
			app.save_settings()
			if property.ends_with("_volume"):
				app.apply_audio()
				# Yeni düzey duyulsun.
				app.sfx.play("menu")
				return
			# Fareyle sürüklerken ölçek uygulanırsa kaydırıcı elin altından kayar;
			# klavye / kol adımları hemen uygulanır.
			if property != "ui_scale" or not _dragging:
				app.apply_video()
	)
	slider.drag_started.connect(func() -> void: _dragging = true)
	slider.drag_ended.connect(
		func(_changed: bool) -> void:
			_dragging = false
			app.apply_video()
	)
	line.add_child(slider)
	line.add_child(readout)
	sliders[key] = slider


func _language_tab() -> void:
	var texts: Array[String] = [tr("lang.auto"), tr("lang.tr"), tr("lang.en")]
	var order: Array[String] = ["auto", "tr", "en"]
	language_choice = Segmented.new(texts, order.find(app.settings.language))
	language_choice.changed.connect(
		func(i: int) -> void:
			app.settings.language = order[i]
			app.save_settings()
			I18n.apply(order[i])
			_rebuild.call_deferred()
	)
	_line("settings.language").add_child(language_choice)


func _theme_row() -> void:
	var texts: Array[String] = [tr("video.theme_dark"), tr("video.theme_light")]
	theme_choice = Segmented.new(texts, 1 if app.settings.light_theme else 0)
	theme_choice.changed.connect(
		func(i: int) -> void:
			app.settings.light_theme = i == 1
			app.save_settings()
			app.apply_theme()
			_rebuild.call_deferred()
	)
	_line("video.theme").add_child(theme_choice)


## Ekrana uygulanmış tema (testler için).
func theme_of_app() -> Theme:
	return app.ui_theme()


## "Özel" kural setinin değerleri. Bir değeri değiştirmek o seti seçer.
func _match_tab() -> void:
	var values := MatchRules.custom_values(app.config, app.settings.match_rules)
	_rule_stepper("rules.max_bullets", "max_bullets", "max_per_tank", values)
	_rule_stepper("rules.lifetime", "lifetime", "lifetime", values)
	_rule_slider("rules.tank_speed", "tank_speed", values)
	_rule_slider("rules.bullet_speed", "bullet_speed", values)
	var order: Array[String] = ["rare", "normal", "often"]
	var texts: Array[String] = []
	for each in order:
		texts.append(tr("rules.frequency_" + each))
	frequency_choice = Segmented.new(texts, order.find(values["frequency"]))
	frequency_choice.changed.connect(func(i: int) -> void: _set_rule("frequency", order[i]))
	_line("rules.frequency").add_child(frequency_choice)
	_note("rules.hint")
	var reset := button(tr("settings.reset"))
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(_reset_rules)
	_content.add_child(reset)


func _rule_stepper(key: String, rule: String, limit: String, values: Dictionary) -> void:
	var bounds := app.config.get_int_pair("custom_rules." + limit)
	var stepper := Stepper.new(bounds.x, bounds.y, values[rule])
	stepper.changed.connect(func(value: int) -> void: _set_rule(rule, value))
	_line(key).add_child(stepper)
	steppers[key] = stepper


func _rule_slider(key: String, rule: String, values: Dictionary) -> void:
	var bounds := app.config.get_int_pair("custom_rules.speed_percent")
	var line := _line(key)
	var slider := HSlider.new()
	slider.min_value = bounds.x
	slider.max_value = bounds.y
	slider.step = 10
	slider.value = values[rule]
	slider.custom_minimum_size = Vector2(280, 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var readout := label("%d%%" % slider.value)
	readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slider.value_changed.connect(
		func(value: float) -> void:
			readout.text = "%d%%" % value
			_set_rule(rule, int(value))
	)
	line.add_child(slider)
	line.add_child(readout)
	sliders[key] = slider


func _set_rule(rule: String, value: Variant) -> void:
	app.settings.match_rules[rule] = value
	app.settings.last_match["preset"] = MatchRules.CUSTOM
	app.save_settings()


## Değerleri varsayılana döndürür; seçili kural setine dokunmaz.
func _reset_rules() -> void:
	app.settings.match_rules = {}
	app.save_settings()
	_fill_tab()
	tabs.button(tab).grab_focus.call_deferred()


## Dil ya da tema değişince ekran yeniden kurulur.
func _rebuild() -> void:
	if backdrop != null:
		backdrop.color = Tokens.BG
	remove_child(_page)
	_page.queue_free()
	_build_page()
	tabs.button(tab).grab_focus()


func _controls_tab() -> void:
	var names: Array[String] = []
	for i in Settings.PLAYERS:
		names.append(tr("setup.player") % (i + 1))
	player_choice = Segmented.new(names, player, UiTheme.TAB)
	_mark_players()
	player_choice.changed.connect(
		func(i: int) -> void:
			player = i
			_refill.call_deferred(true)
	)
	_content.add_child(player_choice)
	var controls := app.settings.players[player]
	mode_choice = Segmented.new(
		[tr("mode.classic"), tr("mode.direction"), tr("mode.mouse")], controls.mode
	)
	mode_choice.changed.connect(
		func(i: int) -> void:
			controls.mode = i as PlayerControls.Mode
			if controls.mode == PlayerControls.Mode.MOUSE:
				_release_mouse_from_others()
			app.save_settings()
			_refill.call_deferred(false)
	)
	_line("ctl.mode").add_child(mode_choice)
	if controls.mode == PlayerControls.Mode.DIRECTION:
		turn_choice = _option(
			"ctl.turn_style",
			["turn.instant", "turn.smooth"],
			0 if controls.instant_turn else 1,
			func(i: int) -> void: controls.instant_turn = i == 0
		)
	if controls.mode == PlayerControls.Mode.MOUSE:
		mouse_choice = _option(
			"mode.mouse",
			["mouse.keys", "mouse.click"],
			1 if controls.click_to_move else 0,
			func(i: int) -> void: controls.click_to_move = i == 1
		)
	_gamepad_row(controls)
	_binding_rows(controls)


## Her oyuncu düğmesine tankının renginde bir kare: kimin tuşları olduğu bir bakışta görülür.
func _mark_players() -> void:
	var colors := MatchConfig.from_dict(app.config, app.settings.last_match).colors
	for i in Settings.PLAYERS:
		var image := Image.create_empty(CHIP, CHIP, false, Image.FORMAT_RGBA8)
		image.fill(colors[i])
		var option := player_choice.button(i)
		option.icon = ImageTexture.create_from_image(image)
		option.add_theme_constant_override("h_separation", int(Tokens.SPACE_S))


## Sekmeyi yeniden kurar ve odağı az önce kullanılan seçiciye geri verir.
func _refill(on_player: bool) -> void:
	_fill_tab()
	var choice := player_choice if on_player else mode_choice
	choice.button(choice.selected).grab_focus()


## Tek fare = tek oyuncu (CONTROLS §2.3). Belirli kolu olan fareyi kullanmadığı için kalır.
func _release_mouse_from_others() -> void:
	for i in app.settings.players.size():
		var other := app.settings.players[i]
		if i != player and other.mode == PlayerControls.Mode.MOUSE and other.gamepad < 0:
			other.mode = PlayerControls.Mode.CLASSIC


## Mod değişimiyle ortaya çıkan çift atamalar sessiz kalmaz.
func _show_existing_conflicts() -> void:
	for extra in BindingEditor.all_conflicts(app.settings.players):
		var id := app.settings.players[extra.player].get_binding(
			extra.mode, extra.action, extra.slot
		)
		var target := BindingEditor.Slot.new(extra.player, extra.mode, extra.action, extra.slot)
		for holder in BindingEditor.find_conflicts(app.settings.players, target, id):
			if extra.player == player or holder.player == player:
				var other := holder if extra.player == player else extra
				var where := (
					"%s · %s"
					% [tr("setup.player") % (other.player + 1), tr("action." + other.action)]
				)
				_message.text = tr("bind.conflict") % where
				return


func _option(key: String, keys: Array[String], selected: int, apply: Callable) -> Segmented:
	var texts: Array[String] = []
	for each in keys:
		texts.append(tr(each))
	var choice := Segmented.new(texts, selected)
	choice.changed.connect(
		func(i: int) -> void:
			apply.call(i)
			app.save_settings()
	)
	_line(key).add_child(choice)
	return choice


func _gamepad_row(controls: PlayerControls) -> void:
	var values: Array[int] = [PlayerControls.PAD_AUTO, PlayerControls.PAD_NONE]
	for device in Input.get_connected_joypads():
		values.append(device)
	if controls.gamepad >= 0 and not values.has(controls.gamepad):
		values.append(controls.gamepad)
	var texts: Array[String] = [tr("lang.auto"), tr("ctl.gamepad_none")]
	for i in range(2, values.size()):
		texts.append(tr("ctl.gamepad_number") % (values[i] + 1))
	var choice := Segmented.new(texts, values.find(controls.gamepad))
	choice.changed.connect(
		func(i: int) -> void:
			controls.gamepad = values[i]
			app.save_settings()
	)
	_line("ctl.gamepad").add_child(choice)


func _binding_rows(controls: PlayerControls) -> void:
	_message = label("", Tokens.FONT_SMALL, Tokens.TEXT_MUTED)
	var header := _line("bind.action")
	for key: String in ["bind.primary", "bind.secondary"]:
		var title := label(tr(key), Tokens.FONT_SMALL, Tokens.TEXT_MUTED)
		title.custom_minimum_size.x = SLOT_WIDTH
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.add_child(title)
	(header.get_child(0) as Label).add_theme_font_size_override("font_size", Tokens.FONT_SMALL)
	for action in PlayerControls.actions(controls.mode):
		var line := _line("action." + action)
		for slot in PlayerControls.SLOTS:
			var bind := button("")
			bind.custom_minimum_size.x = SLOT_WIDTH
			bind.pressed.connect(start_capture.bind(action, slot))
			line.add_child(bind)
			_bindings["%s:%d" % [action, slot]] = bind
	_content.add_child(_message)
	conflict_panel = column()
	conflict_panel.visible = false
	_conflict_label = label("")
	conflict_panel.add_child(_conflict_label)
	var answers := row()
	var swap := button(tr("bind.swap"), UiTheme.PRIMARY)
	swap.pressed.connect(swap_conflict)
	answers.add_child(swap)
	var cancel := button(tr("bind.cancel"))
	cancel.pressed.connect(cancel_conflict)
	answers.add_child(cancel)
	conflict_panel.add_child(answers)
	_content.add_child(conflict_panel)
	reset_button = button(tr("settings.reset"))
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset_button.pressed.connect(_on_reset)
	_content.add_child(reset_button)
	_refresh_bindings()
	_show_existing_conflicts()


## İlk basış onay ister, ikincisi bu oyuncuyu varsayılana döndürür.
func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		reset_button.text = tr("settings.reset_confirm")
		return
	_reset_armed = false
	var conflicts := BindingEditor.reset_player(app.settings.players, player)
	app.save_settings()
	# Mod da değişmiş olabilir: satırlar yeni moda göre kurulur.
	_fill_tab()
	reset_button.grab_focus()
	if not conflicts.is_empty():
		var other := conflicts[0]
		_message.text = (
			tr("bind.conflict")
			% ("%s · %s" % [tr("setup.player") % (other.player + 1), tr("action." + other.action)])
		)
