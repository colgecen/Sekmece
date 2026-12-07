class_name App
extends Node
## Uygulama kabuğu: ayarlar, istatistik ve ekranlar arası gezinti.

signal quit_requested

const GAME_ARGUMENTS: PackedStringArray = ["players", "modes", "target", "seed"]

var settings_path: String = Settings.DEFAULT_PATH
var stats_path: String = Stats.DEFAULT_PATH
var config: Config
var settings: Settings
var stats: Stats
## Etkin ekran ya da oyun (GameRoot).
var screen: Node
## Testlerde kapatılır.
var quit_enabled: bool = true

var _root: Control = Control.new()


func _ready() -> void:
	config = Config.load_default()
	if not config.is_valid():
		push_error("balance.json geçersiz: %s" % [config.errors])
		get_tree().quit(1)
		return
	Input.use_accumulated_input = false
	RenderingServer.set_default_clear_color(Tokens.BG)
	_add_pad_menu_buttons()
	_load_files()
	I18n.apply(settings.language)
	apply_video()
	_root.theme = UiTheme.build()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	if wants_direct_game(OS.get_cmdline_user_args()):
		start_game()
	else:
		show_screen(&"menu")


## Komut satırında oyun seçeneği varsa menü atlanır (geliştirme ve deneme için).
static func wants_direct_game(args: PackedStringArray) -> bool:
	for arg in args:
		if GAME_ARGUMENTS.has(arg.trim_prefix("--").get_slice("=", 0)):
			return true
	return false


func show_screen(screen_name: StringName) -> void:
	var next: UiScreen
	match screen_name:
		&"menu":
			next = MainMenu.new(self)
		&"setup":
			next = MatchSetup.new(self)
		&"settings":
			next = SettingsScreen.new(self)
		_:
			return
	_replace(next)
	next.navigate.connect(show_screen, CONNECT_DEFERRED)
	_root.add_child(next)


## Maç ayarları ekranından: seçimler hatırlanır, önizlemedeki harita oynanır.
func start_match(setup: MatchConfig, random_seed: int) -> void:
	settings.last_match = setup.to_dict()
	save_settings()
	start_game(setup, random_seed)


## `setup` yoksa oyun komut satırı seçeneklerinden kurulur.
func start_game(setup: MatchConfig = null, random_seed: int = -1) -> void:
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.match_config = setup
	game.random_seed = random_seed
	game.settings = settings
	game.settings_path = settings_path
	_replace(game)
	add_child(game)


## Otomatik -> Türkçe -> English; ekran yeni dille yeniden kurulur.
func cycle_language() -> void:
	var order := Settings.LANGUAGES
	settings.language = order[(order.find(settings.language) + 1) % order.size()]
	save_settings()
	I18n.apply(settings.language)
	show_screen.call_deferred(&"menu")


func save_settings() -> void:
	if not settings_path.is_empty():
		settings.save_to(settings_path)


## Tam ekran, dikey senkron ve arayüz ölçeği. Başsız çalışmada pencere yoktur.
func apply_video() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := (
		DisplayServer.WINDOW_MODE_FULLSCREEN
		if settings.fullscreen
		else DisplayServer.WINDOW_MODE_WINDOWED
	)
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED
	)
	get_window().content_scale_factor = settings.ui_scale


## F11: tam ekran (sabit tuş).
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F11:
		settings.fullscreen = not settings.fullscreen
		save_settings()
		apply_video()


func quit() -> void:
	quit_requested.emit()
	if quit_enabled:
		get_tree().quit()


func _load_files() -> void:
	if settings == null:
		settings = (
			Settings.new() if settings_path.is_empty() else Settings.load_from(settings_path)
		)
		if not settings_path.is_empty() and not FileAccess.file_exists(settings_path):
			settings.save_to(settings_path)
	if stats == null:
		stats = Stats.new() if stats_path.is_empty() else Stats.load_from(stats_path)


func _replace(next: Node) -> void:
	if screen != null:
		screen.get_parent().remove_child(screen)
		screen.queue_free()
	screen = next


## Godot'un menü eylemlerinde kolun A ve B düğmeleri tanımlı değil.
func _add_pad_menu_buttons() -> void:
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var event := InputEventJoypadButton.new()
		event.button_index = pair[1]
		event.device = -1
		if not InputMap.action_has_event(pair[0], event):
			InputMap.action_add_event(pair[0], event)
