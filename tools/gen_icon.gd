extends SceneTree
## Oyun simgesini oyunun kendi tank çiziminden üretir (özgün; dış görsel yok).
##   godot --path . -s tools/gen_icon.gd     -> assets/icon.png (256x256)

const SIZE: int = 256
const OUTPUT: String = "res://assets/icon.png"


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	var target := SubViewport.new()
	target.size = Vector2i(SIZE, SIZE)
	target.transparent_bg = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(target)

	var back := Node2D.new()
	back.draw.connect(
		func() -> void:
			var box := StyleBoxFlat.new()
			box.bg_color = Tokens.BG
			box.border_color = Tokens.WALL
			box.set_border_width_all(10)
			box.set_corner_radius_all(48)
			back.draw_style_box(box, Rect2(4, 4, SIZE - 8, SIZE - 8))
	)
	target.add_child(back)

	var tank := TankView.new()
	tank.setup(TankPalette.default_for(0), Config.load_default())
	var state := TankState.new()
	state.place(0.0, 0.0, -PI / 5.0)
	tank.refresh(state, 1.0, 1.0)
	var holder := Node2D.new()
	holder.position = Vector2(112, 144)
	holder.scale = Vector2.ONE * 380.0
	holder.add_child(tank)
	target.add_child(holder)

	# Sağ üstte seken mermi: oyunun adı.
	var ball := Node2D.new()
	ball.draw.connect(
		func() -> void:
			ball.draw_line(
				Vector2(206, 92),
				Vector2(222, 44),
				Color(TankPalette.default_for(0), 0.5),
				12.0,
				true
			)
			ball.draw_line(
				Vector2(222, 44),
				Vector2(176, 58),
				Color(TankPalette.default_for(0), 0.8),
				12.0,
				true
			)
			ball.draw_circle(Vector2(176, 58), 17.0, Color.WHITE)
	)
	target.add_child(ball)

	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var error := target.get_texture().get_image().save_png(OUTPUT)
	print("simge -> %s (%d)" % [OUTPUT, error])
	quit(0 if error == OK else 1)
