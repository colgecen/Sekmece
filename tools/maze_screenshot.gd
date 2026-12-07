extends SceneTree
## Harita ekran görüntüsü alır (ekran kartı gerekir, --headless ile çalışmaz).
## Ekran dışı SubViewport'a çizer: pencere yöneticisi çözünürlüğü kısamaz. Mantıksal boy ve
## ölçekleme oyundaki `canvas_items` ayarıyla aynıdır (yalnız 16:9 için).
## Kullanım: godot --path . -s tools/maze_screenshot.gd -- 8x5 1280x720 /tam/yol.png [KOD]


func _init() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		printerr("kullanım: -- <hücre WxH> <pencere WxH> <çıktı.png> [harita kodu]")
		quit(2)
		return
	var cells := args[0].split("x")
	var resolution := args[1].split("x")
	var code := args[3] if args.size() > 3 else "7K3M9QX2"

	var target := SubViewport.new()
	target.size = Vector2i(resolution[0].to_int(), resolution[1].to_int())
	target.size_2d_override = Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)
	target.size_2d_override_stretch = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(target)
	RenderingServer.set_default_clear_color(Tokens.BG)

	var config := Config.load_default()
	var thickness := config.get_float("grid.wall_thickness")
	var maze := Maze.from_seed(
		Vector2i(cells[0].to_int(), cells[1].to_int()),
		SeedCode.decode(code),
		config.get_float_pair("grid.wall_removal_ratio")
	)
	var view := MazeView.new()
	view.show_walls(MazeWalls.build(maze, thickness), thickness)
	target.add_child(view)

	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := target.get_texture().get_image()
	var error := image.save_png(args[2])
	print("%s %s -> %dx%d (%s)" % [args[0], code, image.get_width(), image.get_height(), args[2]])
	quit(0 if error == OK else 1)
