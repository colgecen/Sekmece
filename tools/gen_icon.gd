extends SceneTree
## Oyun simgesini oyunun kendi tank çiziminden üretir (özgün; dış görsel yok).
## Yalnız tank, saydam zeminde, kareye taşmadan sığacak en büyük boyda.
##   godot --path . -s tools/gen_icon.gd     -> assets/icon.png (256x256)

const SIZE: int = 256
## Kenarda kalan pay (px).
const MARGIN: int = 4
## Kenarlar yumuşak kalsın diye büyük çizilip küçültülür.
const DRAW_SIZE: int = 1024
const OUTPUT: String = "res://assets/icon.png"


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	var target := SubViewport.new()
	target.size = Vector2i(DRAW_SIZE, DRAW_SIZE)
	target.transparent_bg = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(target)

	var tank := TankView.new()
	tank.setup(TankPalette.default_for(0), Config.load_default())
	var state := TankState.new()
	state.place(0.0, 0.0, -PI / 5.0)
	tank.refresh(state, 1.0, 1.0)
	var holder := Node2D.new()
	holder.position = Vector2.ONE * DRAW_SIZE / 2.0
	holder.scale = Vector2.ONE * 1200.0
	holder.add_child(tank)
	target.add_child(holder)

	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var drawn := target.get_texture().get_image()
	var used := drawn.get_used_rect()
	var tank_image := drawn.get_region(used)
	var fit := float(SIZE - 2 * MARGIN) / maxi(used.size.x, used.size.y)
	var width := roundi(used.size.x * fit)
	var height := roundi(used.size.y * fit)
	tank_image.resize(width, height, Image.INTERPOLATE_LANCZOS)
	var icon := Image.create_empty(SIZE, SIZE, false, tank_image.get_format())
	var corner := Vector2i((SIZE - width) / 2, (SIZE - height) / 2)
	icon.blit_rect(tank_image, Rect2i(Vector2i.ZERO, tank_image.get_size()), corner)
	var args := OS.get_cmdline_user_args()
	var output: String = args[0] if not args.is_empty() else OUTPUT
	var error := icon.save_png(output)
	print("simge -> %s (%d) tank=%dx%d" % [output, error, width, height])
	quit(0 if error == OK else 1)
