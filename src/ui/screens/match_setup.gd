class_name MatchSetup
extends UiScreen
## Maç ayarları (UI §4.2): solda seçimler, sağda canlı harita önizlemesi.

const LABEL_WIDTH: float = 140.0
const PREVIEW_SIZE := Vector2(360, 230)
## Önizleme bundan dar kalacaksa gizlenir (büyük arayüz ölçeği).
const PREVIEW_MINIMUM: float = 120.0
const SIZE_KEYS: Array[String] = [
	"setup.size.small",
	"setup.size.medium",
	"setup.size.large",
	"setup.size.huge",
	"setup.size.custom"
]
const MODE_KEYS: Array[String] = ["mode.classic", "mode.direction", "mode.mouse"]

var setup: MatchConfig
var dial: NumberDial
var target_presets: Segmented
var rules_choice: Segmented
var size_choice: Segmented
var custom_row: HBoxContainer
var width_stepper: Stepper
var height_stepper: Stepper
var bot_stepper: Stepper
var seed_field: LineEdit
var preview: MazePreview
var mode_choices: Array[Segmented] = []
var add_player_button: Button
var start_button: Button

var _presets: Array[int] = []
var _modes: Array[int] = []
var _players_list: VBoxContainer
var _chooser: ColorChooser
var _chooser_player: int = -1
var _warning: Label
var _notes: Label
var _random_seed: int = 0
var _form: VBoxContainer
var _side: VBoxContainer


func _init(owner_app: App) -> void:
	super(owner_app)
	setup = MatchConfig.from_dict(app.config, app.settings.last_match)
	for i in MatchConfig.MAX_HUMANS:
		_modes.append(app.settings.players[i].mode)
	_roll_seed()
	_build()
	_rebuild_players()
	_refresh()


func _ready() -> void:
	start_button.grab_focus()
	resized.connect(_fit_preview)
	# Oyuncu ekleyip çıkarmak da seçimlerin genişliğini değiştirir.
	_form.minimum_size_changed.connect(_fit_preview)
	_fit_preview()


## Önizleme seçimlerden artan genişliği alır; ekran dışına hiçbir şey itmez.
func _fit_preview() -> void:
	var spare := size.x - _form.get_combined_minimum_size().x - Tokens.SPACE_XL * 4.0
	var width := minf(spare, PREVIEW_SIZE.x)
	_side.visible = width >= PREVIEW_MINIMUM
	if _side.visible:
		preview.custom_minimum_size = PREVIEW_SIZE * (width / PREVIEW_SIZE.x)
		_notes.custom_minimum_size.x = width


func back() -> void:
	navigate.emit(&"menu")


func player_rows() -> int:
	return setup.humans


func warning_text() -> String:
	return _warning.text


func add_player() -> void:
	if setup.humans < MatchConfig.MAX_HUMANS:
		setup.humans += 1
		_rebuild_players()
		_refresh()
		_keep_focus()


func remove_player() -> void:
	if setup.humans > 1:
		setup.humans -= 1
		_chooser.visible = false
		_rebuild_players()
		_refresh()
		_keep_focus()


## Basılan düğme kaldırıldı ya da kapandıysa odak yakındaki bir denetime geçer.
func _keep_focus() -> void:
	if not is_inside_tree():
		return
	if not add_player_button.disabled:
		add_player_button.grab_focus()
	else:
		var last := mode_choices[mode_choices.size() - 1]
		last.button(last.selected).grab_focus()


## Tek fare = tek oyuncu (CONTROLS §2.3): son seçen alır, diğeri klasiğe döner.
func _choose_mode(player: int, mode: int) -> void:
	_modes[player] = mode
	if mode != PlayerControls.Mode.MOUSE:
		return
	for i in _modes.size():
		var explicit_pad := app.settings.players[i].gamepad >= 0
		if i != player and _modes[i] == PlayerControls.Mode.MOUSE and not explicit_pad:
			_modes[i] = PlayerControls.Mode.CLASSIC
			if i < mode_choices.size():
				mode_choices[i].select(PlayerControls.Mode.CLASSIC)


## Rengi uygular; başka oyuncuyla karışıyorsa sonradaki yeniden renklendirilir.
func choose_color(player: int, color: Color) -> void:
	setup.colors[player] = color
	var shown: Array[Color] = setup.colors.slice(0, setup.humans)
	var changed := ColorRules.resolve(shown)
	for i in shown.size():
		setup.colors[i] = shown[i]
	_rebuild_players()
	_refresh()
	if not changed.is_empty():
		_warning.text = tr("setup.color_changed") % (changed[0] + 1)


func start() -> void:
	if not setup.problem(app.config).is_empty():
		return
	for i in setup.humans:
		app.settings.players[i].mode = _modes[i] as PlayerControls.Mode
	app.start_match(setup, _random_seed)


func _roll_seed() -> void:
	# Tohum seçimi çekirdek dışıdır: burada gerçek rastgelelik serbest.
	_random_seed = randi() & SeedCode.MAX_VALUE


func _build() -> void:
	var page := column(Tokens.SPACE_M)
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.offset_left = Tokens.SPACE_XL
	page.offset_right = -Tokens.SPACE_XL
	page.offset_top = Tokens.SPACE_M
	page.offset_bottom = -Tokens.SPACE_M
	add_child(page)
	page.add_child(label(tr("setup.title"), Tokens.FONT_TITLE))

	var body := row(Tokens.SPACE_XL)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var form := column()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(form)
	_form = form
	_build_rounds(form)
	_build_map(form)
	_build_rules(form)
	_build_players(form)
	_build_side(body)
	_build_footer(page)


func _field(form: VBoxContainer, key: String) -> HBoxContainer:
	var line := row(Tokens.SPACE_M)
	var name_label := label(tr(key), Tokens.FONT_BODY, Tokens.TEXT_MUTED)
	name_label.custom_minimum_size.x = LABEL_WIDTH
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(name_label)
	form.add_child(line)
	return line


func _translated(keys: Array[String]) -> Array[String]:
	var texts: Array[String] = []
	for key in keys:
		texts.append(tr(key))
	return texts


func _build_rounds(form: VBoxContainer) -> void:
	var line := _field(form, "setup.rounds")
	_presets = app.config.get_int_array("round.target_presets")
	var texts: Array[String] = []
	for preset in _presets:
		texts.append(str(preset))
	target_presets = Segmented.new(texts, _presets.find(setup.target))
	target_presets.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(target_presets)
	dial = NumberDial.new(
		app.config.get_int("round.target_min"), app.config.get_int("round.target_max")
	)
	dial.set_value(setup.target)
	line.add_child(dial)
	target_presets.changed.connect(func(i: int) -> void: dial.set_value(_presets[i]))
	dial.value_changed.connect(
		func(value: int) -> void:
			setup.target = value
			target_presets.select(_presets.find(value))
	)


func _build_map(form: VBoxContainer) -> void:
	var line := _field(form, "setup.map_size")
	size_choice = Segmented.new(_translated(SIZE_KEYS), MatchConfig.SIZES.find(setup.size))
	line.add_child(size_choice)
	size_choice.changed.connect(
		func(i: int) -> void:
			setup.size = MatchConfig.SIZES[i]
			_refresh()
	)
	custom_row = _field(form, "setup.size.custom")
	var low := app.config.get_int_pair("grid.min_size")
	var high := app.config.get_int_pair("grid.max_size")
	custom_row.add_child(label(tr("setup.width"), Tokens.FONT_SMALL, Tokens.TEXT_MUTED))
	width_stepper = Stepper.new(low.x, high.x, setup.custom_size.x)
	custom_row.add_child(width_stepper)
	custom_row.add_child(label(tr("setup.height"), Tokens.FONT_SMALL, Tokens.TEXT_MUTED))
	height_stepper = Stepper.new(low.y, high.y, setup.custom_size.y)
	custom_row.add_child(height_stepper)
	for stepper: Stepper in [width_stepper, height_stepper]:
		stepper.changed.connect(
			func(_value: int) -> void:
				setup.custom_size = Vector2i(width_stepper.value, height_stepper.value)
				_refresh()
		)

	var seed_line := _field(form, "setup.seed")
	seed_field = LineEdit.new()
	seed_field.max_length = SeedCode.LENGTH + 1
	seed_field.text = setup.seed_code
	seed_field.placeholder_text = tr("setup.seed_random")
	seed_field.custom_minimum_size = Vector2(180, Tokens.CONTROL_HEIGHT)
	seed_line.add_child(seed_field)
	seed_field.text_changed.connect(
		func(text: String) -> void:
			setup.seed_code = text.strip_edges().to_upper()
			_refresh()
	)
	var random := button(tr("setup.seed_random"))
	random.pressed.connect(
		func() -> void:
			_roll_seed()
			seed_field.text = ""
			setup.seed_code = ""
			_refresh()
	)
	seed_line.add_child(random)


func _build_rules(form: VBoxContainer) -> void:
	var bots := _field(form, "setup.bots")
	bot_stepper = Stepper.new(0, app.config.get_int("bots.max_bots"), setup.bots)
	bots.add_child(bot_stepper)
	bot_stepper.changed.connect(
		func(value: int) -> void:
			setup.bots = value
			_refresh()
	)
	var difficulty := Segmented.new(
		_translated(["diff.easy", "diff.normal", "diff.hard"]),
		MatchConfig.DIFFICULTIES.find(setup.difficulty)
	)
	_field(form, "setup.difficulty").add_child(difficulty)
	difficulty.changed.connect(func(i: int) -> void: setup.difficulty = MatchConfig.DIFFICULTIES[i])
	rules_choice = Segmented.new(
		_translated(
			[
				"preset.classic",
				"preset.chaos",
				"preset.bullets_only",
				"preset.fast",
				"preset.custom"
			]
		),
		MatchConfig.PRESETS.find(setup.preset)
	)
	_field(form, "setup.preset").add_child(rules_choice)
	rules_choice.changed.connect(
		func(i: int) -> void:
			setup.preset = MatchConfig.PRESETS[i]
			_refresh()
	)


func _build_players(form: VBoxContainer) -> void:
	var line := _field(form, "setup.players")
	var stack := column()
	line.add_child(stack)
	_players_list = column()
	stack.add_child(_players_list)
	_chooser = ColorChooser.new()
	_chooser.visible = false
	_chooser.color_chosen.connect(
		func(color: Color) -> void:
			if _chooser_player >= 0:
				choose_color(_chooser_player, color)
	)
	stack.add_child(_chooser)
	add_player_button = button(tr("setup.add_player"))
	add_player_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_player_button.pressed.connect(add_player)
	stack.add_child(add_player_button)


func _rebuild_players() -> void:
	for child in _players_list.get_children():
		_players_list.remove_child(child)
		child.queue_free()
	mode_choices.clear()
	for i in setup.humans:
		var line := row()
		var swatch := button("")
		swatch.tooltip_text = tr("setup.color")
		swatch.custom_minimum_size = Vector2(Tokens.CONTROL_HEIGHT, Tokens.CONTROL_HEIGHT)
		var box := UiTheme.box(setup.colors[i], Tokens.BORDER, Tokens.BORDER_W)
		for state in ["normal", "hover", "pressed"]:
			swatch.add_theme_stylebox_override(state, box)
		swatch.pressed.connect(_open_chooser.bind(i))
		line.add_child(swatch)
		var name_label := label(tr("setup.player") % (i + 1))
		name_label.custom_minimum_size.x = 90.0
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(name_label)
		var modes := Segmented.new(_translated(MODE_KEYS), _modes[i])
		modes.changed.connect(func(mode: int) -> void: _choose_mode(i, mode))
		line.add_child(modes)
		mode_choices.append(modes)
		if i > 0 and i == setup.humans - 1:
			var remove := button(tr("setup.remove"))
			remove.pressed.connect(remove_player)
			line.add_child(remove)
		_players_list.add_child(line)


func _open_chooser(player: int) -> void:
	var same := _chooser.visible and _chooser_player == player
	_chooser_player = player
	_chooser.set_color(setup.colors[player])
	_chooser.visible = not same


func _build_side(body: HBoxContainer) -> void:
	var side := column(Tokens.SPACE_M)
	body.add_child(side)
	_side = side
	preview = MazePreview.new()
	preview.custom_minimum_size = PREVIEW_SIZE
	side.add_child(preview)
	_notes = label("", Tokens.FONT_SMALL, Tokens.TEXT_MUTED)
	_notes.custom_minimum_size.x = PREVIEW_SIZE.x
	_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_notes)


func _build_footer(page: VBoxContainer) -> void:
	var footer := row(Tokens.SPACE_M)
	page.add_child(footer)
	var back_button := button(tr("setup.back"))
	back_button.pressed.connect(back)
	footer.add_child(back_button)
	_warning = label("", Tokens.FONT_BODY, Tokens.LOSE)
	_warning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_warning.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_warning)
	start_button = button(tr("setup.start"), UiTheme.PRIMARY)
	start_button.custom_minimum_size.x = 180.0
	start_button.pressed.connect(start)
	footer.add_child(start_button)


## Önizleme, uyarılar ve düğme durumları seçimlerle eşitlenir.
func _refresh() -> void:
	custom_row.visible = setup.size == "custom"
	add_player_button.disabled = setup.humans >= MatchConfig.MAX_HUMANS
	var problem := setup.problem(app.config)
	_warning.text = "" if problem.is_empty() else tr(problem)
	start_button.disabled = not problem.is_empty()
	var notes: Array[String] = []
	if setup.preset == MatchRules.CUSTOM:
		notes.append(tr("setup.custom_hint"))
	_notes.text = "\n".join(notes)
	preview.show_map(app.config, setup.map_size(app.config), setup.seed_value(_random_seed))
