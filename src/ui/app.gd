class_name App
extends Node
## Uygulama kabuğu: ayarlar, istatistik ve ekranlar arası gezinti.

signal quit_requested

const REPLAY_DIR: String = "user://replays"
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
## Menü tıkları ve oyun sesleri.
var sfx: Sfx
## Son uygulanan arayüz ölçeği.
var applied_scale: float = 1.0
## Oyunun üstündeki panel (duraklatma, ayarlar, maç sonu); yoksa null.
var overlay: UiScreen

var _root: Control = Control.new()
# Pencereye en son uygulanan "Tam Ekran" ayarı; açılışta pencere normaldir.
var _fullscreen_applied: bool = false
# Oyunun skor şeridinin de üstünde.
var _overlay_layer: CanvasLayer = CanvasLayer.new()
var _overlay_root: Control = Control.new()


func _ready() -> void:
	config = Config.load_default()
	if not config.is_valid():
		push_error("balance.json geçersiz: %s" % [config.errors])
		get_tree().quit(1)
		return
	Input.use_accumulated_input = false
	_add_pad_menu_buttons()
	_load_files()
	I18n.apply(settings.language)
	apply_video()
	sfx = Sfx.new()
	add_child(sfx)
	apply_audio()
	# Her düğme tıklar: ekranlar kurulurken eklenen düğmeler tek yerden bağlanır.
	get_tree().node_added.connect(_hear_button)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_overlay_layer.layer = 5
	add_child(_overlay_layer)
	_overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_overlay_root)
	apply_theme()
	if wants_direct_game(OS.get_cmdline_user_args()):
		start_game()
	else:
		show_screen(&"menu")
		# Yalnız gerçek açılışta (testler ve araçlar uygulamayı alt düğüm olarak kurar).
		if get_tree().current_scene == self:
			_show_splash()


func _show_splash() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var splash := SplashScreen.new()
	layer.add_child(splash)
	splash.tree_exited.connect(layer.queue_free)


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
		&"practice":
			start_practice()
			return
		_:
			return
	_set_overlay(null)
	_replace(next)
	next.navigate.connect(show_screen, CONNECT_DEFERRED)
	_root.add_child(next)


## Maç ayarları ekranından: seçimler hatırlanır, önizlemedeki harita oynanır.
func start_match(setup: MatchConfig, random_seed: int) -> void:
	settings.last_match = setup.to_dict()
	save_settings()
	start_game(setup, random_seed)


## Antrenman: son seçilen harita boyutu ve renkle tek tank. Son maç ayarı değişmez.
func start_practice() -> void:
	var setup := MatchConfig.from_dict(config, settings.last_match)
	setup.humans = 1
	setup.bots = 0
	setup.preset = "classic"
	setup.seed_code = ""
	start_game(setup, randi() & SeedCode.MAX_VALUE, true)


## `setup` yoksa oyun komut satırı seçeneklerinden kurulur.
func start_game(setup: MatchConfig = null, random_seed: int = -1, practice: bool = false) -> void:
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.match_config = setup
	game.practice = practice
	game.random_seed = random_seed
	game.settings = settings
	game.sfx = sfx
	game.settings_path = settings_path
	# Gerçek ayar dosyası kullanılmıyorsa (testler) tur kayıtları da diske yazılmaz.
	game.replay_dir = "" if settings_path.is_empty() else REPLAY_DIR
	_set_overlay(null)
	_replace(game)
	add_child(game)
	game.pause_requested.connect(_show_pause, CONNECT_DEFERRED)
	game.match_finished.connect(_show_match_end)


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
	applied_scale = settings.ui_scale
	if DisplayServer.get_name() == "headless":
		return
	var mode := window_mode_change(settings.fullscreen, _fullscreen_applied)
	_fullscreen_applied = settings.fullscreen
	if mode >= 0:
		DisplayServer.window_set_mode(mode as DisplayServer.WindowMode)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED
	)
	get_window().content_scale_factor = settings.ui_scale


## Koyu ya da açık palet; açık ekranlar metin ve renkleriyle yeniden kurulmalıdır.
func apply_theme() -> void:
	Tokens.apply(settings.light_theme)
	RenderingServer.set_default_clear_color(Tokens.BG)
	_root.theme = UiTheme.build()
	_overlay_root.theme = _root.theme


func ui_theme() -> Theme:
	return _root.theme


## Ayar değiştiyse geçilecek pencere modu; değişmediyse -1 (kullanıcının boyutu korunur).
static func window_mode_change(wanted: bool, applied: bool) -> int:
	if wanted == applied:
		return -1
	return DisplayServer.WINDOW_MODE_FULLSCREEN if wanted else DisplayServer.WINDOW_MODE_WINDOWED


func apply_audio() -> void:
	Sfx.apply_volumes(settings.master_volume, settings.sfx_volume)


func _hear_button(node: Node) -> void:
	var button := node as BaseButton
	if button != null and is_ancestor_of(button):
		button.pressed.connect(sfx.play.bind("menu"))


## F11: tam ekran (sabit tuş).
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F11:
		# Ekrandaki duruma göre: pencere yöneticisiyle tam ekran yapılmışsa F11 çıkarır.
		_fullscreen_applied = (
			DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		)
		settings.fullscreen = not _fullscreen_applied
		save_settings()
		apply_video()


func quit() -> void:
	quit_requested.emit()
	if quit_enabled:
		get_tree().quit()


func _load_files() -> void:
	# Yalnız gerçek oyunda (testler kendi yollarını verir ya da boş bırakır).
	if settings == null and settings_path == Settings.DEFAULT_PATH:
		UserDataMigration.migrate(UserDataMigration.old_directory(), "user://")
	if settings == null:
		settings = (
			Settings.new() if settings_path.is_empty() else Settings.load_from(settings_path)
		)
		if not settings_path.is_empty() and not FileAccess.file_exists(settings_path):
			settings.save_to(settings_path)
	if stats == null:
		stats = Stats.new() if stats_path.is_empty() else Stats.load_from(stats_path)


## Biten maç sayılır (terk edilen sayılmaz) ve sonuç ekranı açılır.
func _show_match_end(winner: int) -> void:
	stats.record_match(winner == 0)
	if not stats_path.is_empty():
		stats.save_to(stats_path)
	_open_match_end()


## Sonuç ekranı; tekrar izlemeden dönüşte de açılır (maç yeniden sayılmaz).
func _open_match_end() -> void:
	var game := screen as GameRoot
	var end := MatchEnd.new(self, game)
	for title: Array in game.tally.titles():
		end.add_line(tr("title.line") % [tr(title[0]), game.tank_name(title[1]), title[2]])
	end.again_requested.connect(_play_again, CONNECT_DEFERRED)
	end.menu_requested.connect(show_screen.bind(&"menu"), CONNECT_DEFERRED)
	end.watch_requested.connect(_show_replay, CONNECT_DEFERRED)
	_set_overlay(end)


func _show_replay() -> void:
	var game := screen as GameRoot
	var viewer := ReplayViewer.new(self, game.last_replay)
	viewer.closed.connect(_open_match_end, CONNECT_DEFERRED)
	_set_overlay(viewer)


## Aynı ayarlarla yeni maç; harita kodu verilmediyse yeni haritalar.
func _play_again() -> void:
	var game := screen as GameRoot
	start_game(game.match_config, randi() & SeedCode.MAX_VALUE)


func _show_pause() -> void:
	var panel := PauseMenu.new(self)
	panel.resumed.connect(_resume_game, CONNECT_DEFERRED)
	panel.settings_requested.connect(_show_pause_settings, CONNECT_DEFERRED)
	panel.menu_requested.connect(show_screen.bind(&"menu"), CONNECT_DEFERRED)
	_set_overlay(panel)


func _show_pause_settings() -> void:
	var page := SettingsScreen.new(self)
	var backdrop := ColorRect.new()
	backdrop.color = Tokens.BG
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(backdrop)
	page.move_child(backdrop, 0)
	page.backdrop = backdrop
	page.closed.connect(_show_pause, CONNECT_DEFERRED)
	_set_overlay(page)


func _resume_game() -> void:
	var game := screen as GameRoot
	if game == null:
		return
	_set_overlay(null)
	game.apply_settings()
	game.resume()


func _set_overlay(next: UiScreen) -> void:
	if overlay != null:
		_overlay_root.remove_child(overlay)
		overlay.queue_free()
	overlay = next
	if next != null:
		_overlay_root.add_child(next)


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
