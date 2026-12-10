extends Node
## Oyunun birkaç saniyelik rastgele oyundan ekran görüntüsü (görsel denetim için).
## godot --path . tools/game_screenshot.tscn -- /tam/yol.png [saniye] [light]

const SIZE := Vector2i(1280, 720)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := args[1].to_float() if args.size() > 1 else 1.2
	Tokens.apply(args.has("light"))
	var target := SubViewport.new()
	target.size = SIZE
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(target)
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.settings_path = ""
	target.add_child(game)
	game.set_process(false)
	var rng := Pcg32.new(5)
	var codes: Array[Key] = [KEY_W, KEY_Q, KEY_D, KEY_UP, KEY_LEFT]
	for frame in int(seconds * 60):
		if frame % 12 == 0:
			for code in codes:
				var event := InputEventKey.new()
				event.physical_keycode = code
				event.pressed = rng.next_bounded(3) > 0
				game.router.handle_event(event)
		game.advance(1.0 / 60.0)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error := target.get_texture().get_image().save_png(args[0])
	print("tick=%d mermi=%d" % [game.sim.tick, game.sim.bullets.count])
	get_tree().quit(0 if error == OK else 1)
