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
	add_child(maze_view)
	board = BoardView.new()
	maze_view.add_child(board)
	if router.mouse_player >= 0:
		_crosshair = Crosshair.new()
		add_child(_crosshair)
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_start_round()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	advance(delta)


## Bir kare: gereken sayıda sabit adım atar, sonra görünümü günceller.
func advance(delta: float) -> void:
	if paused:
		return
	for step in stepper.advance(delta):
		sim.step(router.sample(sim.tanks))
		board.on_events(sim)
	board.refresh(sim, stepper.alpha(), delta)


func _unhandled_input(event: InputEvent) -> void:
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


func _start_round() -> void:
	var size := MazeSize.from_preset(config, config.get_string("grid.default_size"))
	var maze := Maze.from_seed(
		size, options.seed_value, config.get_float_pair("grid.wall_removal_ratio")
	)
	var thickness := config.get_float("grid.wall_thickness")
	var walls := MazeWalls.build(maze, thickness)
	sim = Simulation.new(config, walls, options.seed_value)
	# Geçici köşe yerleşimi; kurallı yerleşim T-036'da.
	var corners: Array[Vector2] = [
		Vector2(0.5, 0.5),
		Vector2(size.x - 0.5, size.y - 0.5),
		Vector2(size.x - 0.5, 0.5),
		Vector2(0.5, size.y - 0.5)
	]
	for i in options.players:
		var index := sim.add_tank(corners[i].x, corners[i].y, 0.0)
		sim.tanks[index].instant_turn = router.players[i].instant_turn
	router.set_maze(maze)
	maze_view.show_walls(walls, thickness)
	board.setup_round(sim, config)
