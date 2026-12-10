extends Node
## Bir arayüz ekranının görüntüsünü ekran dışı viewport'ta alır.
## godot --path . tools/ui_screenshot.tscn -- <ekran> <tr|en> <GxY> <çıktı.png> [ölçek] [light]
## Ekranlar: font (yazı örneği), menu ve App.show_screen'in tanıdığı diğer adlar.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var screen := args[0]
	var resolution := args[2].split("x")
	TranslationServer.set_locale(args[1])
	var target := SubViewport.new()
	target.size = Vector2i(resolution[0].to_int(), resolution[1].to_int())
	var ui_scale := args[4].to_float() if args.size() > 4 else 1.0
	target.size_2d_override = Vector2i(roundi(1280.0 / ui_scale), roundi(720.0 / ui_scale))
	target.size_2d_override_stretch = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(target)
	_build(screen, args[1], target)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error := target.get_texture().get_image().save_png(args[3])
	get_tree().quit(0 if error == OK else 1)


func _build(screen: String, language: String, target: SubViewport) -> void:
	RenderingServer.set_default_clear_color(Tokens.BG)
	if screen == "font":
		_font_sample(target)
		return
	var app: App = load("res://src/ui/app.tscn").instantiate()
	app.settings_path = ""
	app.stats_path = ""
	app.settings = Settings.new()
	app.settings.language = language
	app.settings.light_theme = OS.get_cmdline_user_args().has("light")
	app.stats = Stats.new()
	app.stats.matches = 1042
	app.stats.wins = 627
	app.stats.losses = 415
	target.add_child(app)
	if screen == "end":
		_finish_a_match(app)
	elif screen.begins_with("settings:"):
		app.show_screen("settings")
		(app.screen as SettingsScreen).show_tab(screen.get_slice(":", 1).to_int())
	elif screen != "menu":
		app.show_screen(screen)


## Dört tanklı bir maçı elle bitirip sonuç ekranını açar.
func _finish_a_match(app: App) -> void:
	var setup := MatchConfig.defaults(app.config)
	setup.bots = 3
	setup.target = 10
	app.start_match(setup, 12345)
	var game := app.screen as GameRoot
	game.set_process(false)
	game.match_state.scores = PackedInt32Array([9, 4, 7, 2])
	game.tally.shots = PackedInt32Array([41, 63, 22, 18])
	game.tally.kills = PackedInt32Array([9, 4, 7, 2])
	game.tally.self_hits = PackedInt32Array([1, 3, 0, 0])
	for i in game.sim.tanks.size():
		game.sim.tanks[i].alive = i == 0
	game.advance(1.0 / 60.0)


func _font_sample(target: SubViewport) -> void:
	var column := VBoxContainer.new()
	column.theme = UiTheme.build()
	column.position = Vector2(64, 48)
	target.add_child(column)
	var samples: Array = [
		[Tokens.FONT_SCORE, "ZAFER  YENİLGİ  1000"],
		[Tokens.FONT_TITLE, "İIıi ĞğŞşÖöÜüÇç"],
		[Tokens.FONT_HEADING, "Oyna · Ayarlar · Çıkış · Başlat"],
		[Tokens.FONT_BODY, "Oyuncu 2 oyun kolu çıktı. Geri tak ya da Enter'a bas"],
		[Tokens.FONT_SMALL, "VICTORY DEFEAT 0123456789"],
	]
	for sample: Array in samples:
		var label := Label.new()
		label.text = sample[1]
		label.add_theme_font_size_override("font_size", sample[0])
		column.add_child(label)
