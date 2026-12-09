class_name ReplayViewer
extends UiScreen
## Son turun tekrarı (SPEC §9): üstte ince şerit (hız, baştan, geri), altında tur.

signal closed

const BAR_HEIGHT: float = 56.0

var speed: Segmented
## Uyumsuz kayıtta null.
var player: ReplayPlayer

var _replay: Replay
var _stepper: FixedStepper
var _maze_view: MazeView
var _board: BoardView
var _status: Label
var _back: Button


func _init(owner_app: App, replay: Replay) -> void:
	super(owner_app)
	_replay = replay
	var backdrop := ColorRect.new()
	backdrop.color = Tokens.BG
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_maze_view = MazeView.new()
	_maze_view.top_inset = BAR_HEIGHT
	add_child(_maze_view)
	_board = BoardView.new()
	_maze_view.add_child(_board)
	_build_bar()
	if replay.compatible(ProjectSettings.get_setting("application/config/version"), app.config):
		restart()
	else:
		_status.text = tr("replay.incompatible")


func _ready() -> void:
	_back.grab_focus()


func back() -> void:
	closed.emit()


## Turu baştan kurar.
func restart() -> void:
	player = ReplayPlayer.new(_replay, app.config)
	var rules := _replay.rules_from(app.config)
	var colors: Array[Color] = []
	for code in _replay.colors:
		colors.append(Color.html(code))
	_stepper = FixedStepper.new(
		app.config.get_int("sim.tick_hz"), app.config.get_int("sim.max_steps_per_frame")
	)
	_maze_view.show_walls(player.sim.walls, rules.get_float("grid.wall_thickness"))
	_board.bullets.high_contrast = app.settings.high_contrast
	_board.bullets.sparks_enabled = app.settings.bounce_sparks
	_board.set_marks(app.settings.tank_numbers, app.settings.tank_patterns)
	_board.tracks.enabled = app.settings.track_trails
	_board.setup_round(player.sim, rules, -1, colors)
	_status.text = ""


func status_text() -> String:
	return _status.text


func _process(delta: float) -> void:
	advance(delta)


## Bir kare: hıza göre gereken kadar kayıtlı tick oynatılır.
func advance(delta: float) -> void:
	if player == null:
		return
	var scale_now := 1.0 if speed.selected == 0 else app.config.get_float("round.slowmo_scale")
	if player.finished():
		_board.refresh(player.sim, 1.0, delta * scale_now)
		return
	for step in _stepper.advance(delta, scale_now):
		player.step()
		_board.on_events(player.sim)
		app.sfx.on_events(player.sim.events)
		if player.finished():
			_status.text = tr("replay.done" if player.matches() else "replay.mismatch")
			break
	app.sfx.flush()
	_board.refresh(player.sim, _stepper.alpha(), delta * scale_now)


func _build_bar() -> void:
	var bar := row(Tokens.SPACE_M)
	bar.position = Vector2(Tokens.SPACE_M, Tokens.SPACE_S)
	add_child(bar)
	var title := label(tr("replay.title"), Tokens.FONT_HEADING)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(title)
	speed = Segmented.new([tr("replay.normal"), tr("replay.slow")], 0)
	bar.add_child(speed)
	var again := button(tr("replay.restart"))
	again.pressed.connect(
		func() -> void:
			if player != null:
				restart()
	)
	bar.add_child(again)
	_back = button(tr("setup.back"))
	_back.pressed.connect(back)
	bar.add_child(_back)
	_status = label("", Tokens.FONT_BODY, Tokens.TEXT_MUTED)
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_status)
