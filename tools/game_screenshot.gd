extends Node
## Oyunun birkaç saniyelik rastgele oyundan ekran görüntüsü (görsel denetim için).
## godot --path . tools/game_screenshot.tscn -- /tam/yol.png [saniye] [light] [dil]

const SIZE := Vector2i(1280, 720)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := args[1].to_float() if args.size() > 1 else 1.2
	# README görüntüleri İngilizcedir; varsayılan da o.
	TranslationServer.set_locale(args[3] if args.size() > 3 else "en")
	Tokens.apply(args.has("light"))
	var target := SubViewport.new()
	target.size = SIZE
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(target)
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.settings_path = ""
	var settings := Settings.new()
	settings.language = "en"
	game.settings = settings
	# Görüntü bir maçın ortasından: botlar dövüşürken canlı tanklar görünsün.
	var setup := MatchConfig.defaults(Config.load_default())
	setup.humans = 0
	setup.bots = 4
	setup.preset = "chaos"
	setup.difficulty = "hard"
	game.match_config = setup
	game.random_seed = 7
	target.add_child(game)
	game.set_meta("capture", true)
	game.set_process(false)
	for frame in int(seconds * 60):
		game.paused = false
		game.advance(1.0 / 60.0)
		await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error := target.get_texture().get_image().save_png(args[0])
	print("tick=%d mermi=%d" % [game.sim.tick, game.sim.bullets.count])
	get_tree().quit(0 if error == OK else 1)
