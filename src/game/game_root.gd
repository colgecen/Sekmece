class_name GameRoot
extends Node
## Sabit adım sürücüsü ve sahne yönetimi (ARCHITECTURE §3). Oyun mantığı çekirdektedir;
## burası girdiyi toplar, adım attırır ve görünümleri ara değerlemeyle günceller.

## Oyuncu Esc / Start ile duraklattı.
signal pause_requested
## Maç bitti; `winner` kazanan tankın sırası.
signal match_finished(winner: int)

## Kısa bildirimlerin ekranda kalma süresi.
const NOTICE_SECONDS: float = 2.5

var config: Config
## Maçın kuralları: temel ayarın üstüne seçilen kural seti; maç boyunca sabittir.
var rules: Config
var settings: Settings
## Uygulamanın ses çaları; yoksa (sahne tek başına) sessizdir.
var sfx: Sfx
## Antrenman: tek ölümsüz tank, nişan yolu; tur bitmez, kayıt tutulmaz (SPEC §9).
var practice: bool = false
## Yalnız antrenmanda; yoksa null.
var aim_path: AimPath
## Maç ayarı; verilmezse komut satırı seçeneklerinden kurulur.
var match_config: MatchConfig
## Harita kodu yoksa kullanılacak tohum (-1: yeni rastgele).
var random_seed: int = -1
## Boşsa ayarlar yalnız bellektedir (testler gerçek dosyaya dokunmasın).
var settings_path: String = Settings.DEFAULT_PATH
## Boşsa tur kayıtları diske yazılmaz.
var replay_dir: String = ""
## Süren turun kaydı ve son biten turunki.
var recording: Replay
var last_replay: Replay
var options: LaunchOptions
var sim: Simulation
var stepper: FixedStepper
var router: InputRouter
var maze_view: MazeView
var board: BoardView
## Bu turun botları.
var squad: BotSquad
## Pencere odağı yok.
var paused: bool = false
## Kullanılan bir kol çıkarıldı.
var pad_paused: bool = false
## Oyuncu duraklattı.
var user_paused: bool = false
var round_state: RoundState
var round_number: int = 0
## 1 normal; tur biterken ağır çekim.
var time_scale: float = 1.0
## Son ölümde ekran sarsıntısı.
var shake: ScreenShake
var match_state: MatchState
## Maç sonu unvanları için sayaçlar.
var tally: MatchTally
var hud: Hud
## Şu anki turun harita tohumu.
var round_seed: int = 0
## F3 kaplaması; kapalıyken yoktur.
var debug_overlay: DebugOverlay
## Son sim adımının süresi; yalnız kaplama açıkken ölçülür (-1: ölçülmedi).
var last_step_usec: int = -1

var _crosshair: Crosshair
# İnsanların (yönlendiriciden) ve botların girdileri.
var _inputs: Array[InputFrame] = []
var _colors: Array[Color] = []
var _maze: Maze
# Maç başında alınan "Özel" kural değerleri (kayda da yazılır).
var _custom_rules: Dictionary = {}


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
	_load_settings()
	I18n.apply(settings.language)
	stepper = FixedStepper.new(
		config.get_int("sim.tick_hz"), config.get_int("sim.max_steps_per_frame")
	)
	if match_config == null:
		match_config = MatchConfig.defaults(config)
		match_config.humans = options.players
		# Tek oyuncuya bir bot; birden çok insan birbirine karşı.
		match_config.bots = 1 if options.players == 1 else 0
		match_config.target = options.target
	if random_seed >= 0:
		options.seed_value = random_seed
	options.players = match_config.humans
	router = InputRouter.new(options.controls(settings))
	shake = ScreenShake.new(config)
	maze_view = MazeView.new()
	maze_view.name = "MazeView"
	maze_view.top_inset = Tokens.HUD_HEIGHT
	add_child(maze_view)
	board = BoardView.new()
	maze_view.add_child(board)
	if practice:
		aim_path = AimPath.new()
		maze_view.add_child(aim_path)
	_apply_cosmetics()
	_crosshair = Crosshair.new()
	add_child(_crosshair)
	hud = Hud.new()
	add_child(hud)
	start_match()
	router.assign_pads(PackedInt32Array(Input.get_connected_joypads()))
	Input.joy_connection_changed.connect(on_pad_changed)
	_update_pointer()
	if settings.recovered:
		hud.show_notice(tr("error.settings_corrupt"), NOTICE_SECONDS * 2.0)


## App ayarları hazır veriyorsa onlar kullanılır.
func _load_settings() -> void:
	if settings != null:
		return
	if settings_path.is_empty():
		settings = Settings.new()
		return
	settings = Settings.load_from(settings_path)
	# İlk açılışta (ya da bozuk dosyadan sonra) elle düzenlenebilsin diye dosya yazılır.
	if not FileAccess.file_exists(settings_path):
		settings.save_to(settings_path)


## Yalnız görünümü etkileyen ayarlar.
func _apply_cosmetics() -> void:
	board.bullets.high_contrast = settings.high_contrast
	board.bullets.sparks_enabled = settings.bounce_sparks
	board.tracks.enabled = settings.track_trails
	board.set_marks(settings.tank_numbers, settings.tank_patterns)


## Ağır çekim kapalıysa tur bitişi normal hızda oynar.
func _slow_scale() -> float:
	return config.get_float("round.slowmo_scale") if settings.slow_motion else 1.0


## Skorları sıfırlar ve ilk turu kurar.
func start_match() -> void:
	_custom_rules = {}
	if match_config.preset == MatchRules.CUSTOM:
		_custom_rules = MatchRules.custom_values(config, settings.match_rules)
	rules = MatchRules.apply(config, match_config.preset, _custom_rules)
	match_state = MatchState.new(rules, match_config.tank_count(), match_config.target)
	tally = MatchTally.new(match_config.tank_count())
	round_number = 0
	_colors = match_config.tank_colors()
	_collect_inputs()
	_setup_hud()
	_start_round()


## Skor şeridi; antrenmanda skor ve hedef yoktur.
func _setup_hud() -> void:
	if practice:
		hud.setup([] as Array[Color], 0)
	else:
		hud.setup(_colors, match_state.target)
		hud.show_scores(match_state.scores)
	_show_round()


func _show_round() -> void:
	if practice:
		hud.show_title(tr("menu.practice"))
	else:
		hud.show_round(round_number)


func tank_color(index: int) -> Color:
	return _colors[index]


## Tankın görünen adı: önce insanlar, sonra botlar.
func tank_name(index: int) -> String:
	if index < match_config.humans:
		return tr("setup.player") % (index + 1)
	return tr("bot.name") % (index - match_config.humans + 1)


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Kol tak-çıkar (CONTROLS §3).
func on_pad_changed(device: int, connected: bool) -> void:
	if connected:
		var player := router.pad_connected(device)
		if player >= 0:
			# Birden çok kol çıkmışsa hepsi dönene kadar (ya da Enter'a dek) beklenir.
			pad_paused = pad_paused and router.has_lost_pads()
			if not pad_paused:
				hud.show_notice(tr("pad.connected") % (player + 1), NOTICE_SECONDS)
	else:
		var player := router.pad_disconnected(device)
		if player >= 0:
			pad_paused = true
			hud.show_notice(tr("pad.disconnected") % (player + 1), INF)
	_update_pointer()


## Fare modunda sistem imleci gizlenir, yerine nişan çizilir.
func _update_pointer() -> void:
	var aiming := router.mouse_player >= 0
	_crosshair.visible = aiming
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if aiming else Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	advance(delta)


## Bir kare: gereken sayıda sabit adım atar, sonra görünümü günceller.
func advance(delta: float) -> void:
	if user_paused:
		return
	hud.refresh(delta)
	if not paused and not pad_paused:
		maze_view.set_shake(shake.advance(delta))
	if match_state.is_over():
		# Sonuç ekranının arkasında animasyonlar sürer, oyun ilerlemez.
		board.refresh(sim, 1.0, delta)
		return
	if paused or pad_paused:
		return
	for step in stepper.advance(delta, time_scale):
		router.sample(sim.tanks)
		squad.update(sim, _inputs)
		if not practice:
			recording.record(_inputs, sim.tanks)
		if debug_overlay == null:
			sim.step(_inputs)
		else:
			var started := Time.get_ticks_usec()
			sim.step(_inputs)
			last_step_usec = Time.get_ticks_usec() - started
		tally.record(sim.events)
		board.on_events(sim)
		if sfx != null:
			sfx.on_events(sim.events)
		if settings.screen_shake and _last_death():
			shake.start()
		if round_state.update(sim):
			_finish_round(round_state.winner)
			break
		var decider := _match_decider()
		if decider >= 0:
			# Maçı belirleyen vuruş: sonuç ekranı beklemeden açılır (SPEC §5).
			_finish_round(decider)
			break
		if round_state.is_ending() and time_scale > _slow_scale():
			# Ağır çekim ölüm anında başlar: karenin kalan normal hızlı adımları bırakılır.
			time_scale = _slow_scale()
			break
	if sfx != null:
		sfx.flush()
	board.refresh(sim, stepper.alpha(), delta * time_scale)
	if aim_path != null:
		aim_path.refresh(sim.tanks[0])
	if debug_overlay != null:
		debug_overlay.refresh(last_step_usec, sim.bullets.count, round_seed)


func pause() -> void:
	if user_paused or match_state.is_over():
		return
	user_paused = true
	router.release_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_requested.emit()


func resume() -> void:
	user_paused = false
	router.release_all()
	_update_pointer()


## Ayarlar maç sırasında değişmiş olabilir: kontroller, seçenekler ve dil yeniden uygulanır.
func apply_settings() -> void:
	I18n.apply(settings.language)
	# Yönlendirici korunur: tak-çıkarla yapılan kol dağılımı, nişan ve hedef kaybolmaz.
	router.set_players(options.controls(settings))
	round_state.set_time_scale(rules, _slow_scale())
	time_scale = _slow_scale() if round_state.is_ending() else 1.0
	_collect_inputs()
	for i in match_config.humans:
		sim.tanks[i].instant_turn = router.players[i].instant_turn
	_apply_cosmetics()
	_restyle()
	if not settings.screen_shake:
		shake.stop()
		maze_view.set_shake(Vector2.ZERO)
	_setup_hud()


## Tema duraklatma menüsünden değişmiş olabilir.
func _restyle() -> void:
	maze_view.queue_redraw()
	_crosshair.queue_redraw()
	hud.restyle()
	board.restyle()
	if debug_overlay != null:
		_toggle_debug()
		_toggle_debug()


## İnsanlar yönlendiriciden; botların çerçevelerini takım doldurur.
func _collect_inputs() -> void:
	_inputs = router.frames.duplicate()
	for bot in match_config.bots:
		_inputs.append(InputFrame.new())


static func _is_pause(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE
	var pad := event as InputEventJoypadButton
	return pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START


func _toggle_debug() -> void:
	if debug_overlay == null:
		debug_overlay = DebugOverlay.new()
		add_child(debug_overlay)
		debug_overlay.refresh(0, sim.bullets.count, round_seed)
	else:
		remove_child(debug_overlay)
		debug_overlay.queue_free()
		debug_overlay = null
		last_step_usec = -1


func _unhandled_input(event: InputEvent) -> void:
	var hotkey := event as InputEventKey
	if hotkey != null and hotkey.pressed and not hotkey.echo and hotkey.physical_keycode == KEY_F3:
		_toggle_debug()
		return
	# Duraklamışken Esc / Start paneli yöneten arayüzündür: burada tüketilmez.
	if _is_pause(event) and not user_paused and not match_state.is_over():
		get_viewport().set_input_as_handled()
		pause()
		return
	if user_paused:
		return
	if match_state.is_over():
		return
	if pad_paused and hotkey != null and hotkey.pressed and hotkey.physical_keycode == KEY_ENTER:
		pad_paused = false
		hud.show_notice("", 0.0)
		return
	var pointer := event as InputEventMouse
	if pointer != null:
		_track_mouse(pointer.position)
	router.handle_event(event)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			if not has_meta("capture"):
				paused = true
			if router != null:
				router.release_all()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			paused = false


func _track_mouse(screen: Vector2) -> void:
	var cell := maze_view.cell_at(screen)
	router.set_mouse(cell.x, cell.y)
	_crosshair.position = screen


## Bu adımda biri öldü ve ayakta en çok bir tank kaldı mı (turu bitiren ölüm).
func _last_death() -> bool:
	if sim.tanks.size() < 2 or sim.alive_count() > 1:
		return false
	for e in sim.events.count:
		if sim.events.type[e] == EventQueue.Type.DEATH:
			return true
	return false


## Tek tank kaldıysa ve bu turun puanı onu hedefe ulaştırıyorsa o tank; yoksa -1.
func _match_decider() -> int:
	if not round_state.is_ending() or sim.alive_count() != 1:
		return -1
	for i in sim.tanks.size():
		if sim.tanks[i].alive and match_state.scores[i] + 1 >= match_state.target:
			return i
	return -1


func _finish_round(winner: int) -> void:
	_keep_recording()
	match_state.record_round(winner)
	hud.show_scores(match_state.scores)
	if match_state.is_over():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		match_finished.emit(match_state.winner)
		return
	# Yükleme yok: yeni harita aynı karede hazırdır.
	_start_round()


## İlk tur verilen tohumu kullanır; sonrakiler ondan türetilir.
func _next_seed() -> int:
	var base := match_config.seed_value(options.seed_value)
	if round_number == 1:
		return base
	return Pcg32.new(base, round_number).next_u32()


func _start_round() -> void:
	round_number += 1
	time_scale = 1.0
	round_seed = _next_seed()
	recording = _new_recording()
	recording.scores = match_state.scores.duplicate()
	# Antrenman silah denemek içindir: her elde kutu vardır.
	var base_seed := match_config.seed_value(options.seed_value)
	recording.crates = practice or MatchState.is_crate_round(rules, base_seed, round_number)
	# Tur kaydın kendi kurucusuyla kurulur: oynatma aynı başlangıcı üretir.
	sim = recording.create_simulation(config)
	var walls := sim.walls
	for i in match_config.humans:
		sim.tanks[i].instant_turn = router.players[i].instant_turn
	squad = _make_squad(walls)
	round_state = RoundState.new(rules, sim.tanks.size(), _slow_scale())
	_maze = walls.maze
	router.set_maze(_maze)
	maze_view.show_walls(walls, rules.get_float("grid.wall_thickness"))
	board.setup_round(sim, rules, 0, _colors)
	if practice:
		sim.tanks[0].immortal = true
		aim_path.setup_round(rules, walls, _colors[0])
	_show_round()


func _make_squad(walls: MazeWalls) -> BotSquad:
	var seats := PackedInt32Array()
	var levels := PackedStringArray()
	for i in match_config.bots:
		seats.append(match_config.humans + i)
		levels.append(match_config.difficulty)
	return BotSquad.new(rules, walls, round_seed, seats, levels)


func _new_recording() -> Replay:
	var colors := PackedStringArray()
	var levels := PackedStringArray()
	for i in match_config.tank_count():
		colors.append(_colors[i].to_html(false))
		levels.append("" if i < match_config.humans else match_config.difficulty)
	return Replay.start(
		ProjectSettings.get_setting("application/config/version"),
		config,
		match_config.preset,
		_custom_rules,
		match_config.map_size(config),
		round_seed,
		colors,
		levels
	)


## Biten turun kaydı saklanır (son birkaç tur, ARCHITECTURE §4).
func _keep_recording() -> void:
	recording.finish(sim.state_hash())
	last_replay = recording
	if not replay_dir.is_empty():
		ReplayStore.new(replay_dir, config.get_int("replay.keep_rounds")).save(last_replay)
