class_name GameRoot
extends Node
## Sabit adım sürücüsü ve sahne yönetimi (ARCHITECTURE §3). Oyun mantığı çekirdektedir;
## burası girdiyi toplar, adım attırır ve görünümleri ara değerlemeyle günceller.

var config: Config
var options: LaunchOptions
var sim: Simulation
var stepper: FixedStepper
var router: InputRouter
var maze_view: MazeView
var board: BoardView
var paused: bool = false
var round_state: RoundState
var round_number: int = 0
## 1 normal; tur biterken ağır çekim.
var time_scale: float = 1.0
var match_state: MatchState
var hud: Hud

var _crosshair: Crosshair


func _ready() -> void:
	# Düşük girdi gecikmesi: olaylar birikmeden, geldikleri anda işlenir (PHYSICS §2).
	Input.use_accumulated_input = false
	RenderingServer.set_default_clear_color(Tokens.BG)
	config = Config.load_default()
	if not config.is_valid():
		push_error("balance.json geçersiz: %s" % [config.errors])
		get_tree().quit(1)
		return
	options = LaunchOptions.parse(OS.get_cmdline_user_args(), config)
	stepper = FixedStepper.new(
		config.get_int("sim.tick_hz"), config.get_int("sim.max_steps_per_frame")
	)
	router = InputRouter.new(options.controls())
	maze_view = MazeView.new()
	maze_view.name = "MazeView"
	maze_view.top_inset = Tokens.HUD_HEIGHT
	add_child(maze_view)
	board = BoardView.new()
	maze_view.add_child(board)
	if router.mouse_player >= 0:
		_crosshair = Crosshair.new()
		add_child(_crosshair)
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	hud = Hud.new()
	add_child(hud)
	start_match()


## Skorları sıfırlar ve ilk turu kurar.
func start_match() -> void:
	match_state = MatchState.new(config, options.players, options.target)
	round_number = 0
	hud.setup(options.players, match_state.target)
	_start_round()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	advance(delta)


## Bir kare: gereken sayıda sabit adım atar, sonra görünümü günceller.
func advance(delta: float) -> void:
	if paused or match_state.is_over():
		return
	for step in stepper.advance(delta, time_scale):
		sim.step(router.sample(sim.tanks))
		board.on_events(sim)
		if round_state.update(sim):
			_finish_round()
			break
		if round_state.is_ending() and time_scale == 1.0:
			# Ağır çekim ölüm anında başlar: karenin kalan normal hızlı adımları bırakılır.
			time_scale = config.get_float("round.slowmo_scale")
			break
	board.refresh(sim, stepper.alpha(), delta * time_scale)


func _unhandled_input(event: InputEvent) -> void:
	if match_state.is_over():
		var key := event as InputEventKey
		if key != null and key.pressed and key.physical_keycode == KEY_ENTER:
			# Yeni maç yeni haritalarla başlar.
			options.seed_value = randi() & SeedCode.MAX_VALUE
			start_match()
		return
	var pointer := event as InputEventMouse
	if pointer != null:
		_track_mouse(pointer.position)
	router.handle_event(event)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			paused = true
			if router != null:
				router.release_all()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			paused = false


func _track_mouse(screen: Vector2) -> void:
	var cell := maze_view.to_local(screen)
	router.set_mouse(cell.x, cell.y)
	if _crosshair != null:
		_crosshair.position = screen


func _finish_round() -> void:
	match_state.record_round(round_state.winner)
	hud.show_scores(match_state.scores)
	if match_state.is_over():
		hud.show_winner(match_state.winner)
		return
	# Yükleme yok: yeni harita aynı karede hazırdır.
	_start_round()


## İlk tur verilen tohumu kullanır; sonrakiler ondan türetilir.
func _round_seed() -> int:
	if round_number == 1:
		return options.seed_value
	return Pcg32.new(options.seed_value, round_number).next_u32()


func _start_round() -> void:
	round_number += 1
	time_scale = 1.0
	var size := MazeSize.from_preset(config, config.get_string("grid.default_size"))
	var seed_value := _round_seed()
	var maze := Maze.from_seed(size, seed_value, config.get_float_pair("grid.wall_removal_ratio"))
	var thickness := config.get_float("grid.wall_thickness")
	var walls := MazeWalls.build(maze, thickness)
	sim = Simulation.new(config, walls, seed_value)
	Spawner.place_tanks(sim, options.players, config)
	for i in options.players:
		sim.tanks[i].instant_turn = router.players[i].instant_turn
	round_state = RoundState.new(config, sim.tanks.size(), config.get_float("round.slowmo_scale"))
	router.set_maze(maze)
	maze_view.show_walls(walls, thickness)
	board.setup_round(sim, config)
	hud.show_round(round_number)
