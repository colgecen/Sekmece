extends Node2D
## Tank önizleme sahnesi (TANKS §7): 12 renk x (duran, ateş, kalkan) x (1x, 0.5x, 0.25x).
## Ölüm animasyonu T-090'da eklenir. Ekran görüntüsü için:
## godot --path . tools/tank_preview.tscn -- /tam/yol.png

const CELL_PX := 90.0
const SIZE := Vector2i(1280, 720)


func _ready() -> void:
	RenderingServer.set_default_clear_color(Tokens.BG)
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_build(self)
		return
	var target := SubViewport.new()
	target.size = SIZE
	target.msaa_2d = get_viewport().msaa_2d
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(target)
	_build(target)
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error := target.get_texture().get_image().save_png(args[0])
	print("önizleme -> %s" % args[0])
	get_tree().quit(0 if error == OK else 1)


func _build(parent: Node) -> void:
	var config := Config.load_default()
	var scales: Array[float] = [1.0, 0.5, 0.25]
	var tops: Array[float] = [40.0, 430.0, 640.0]
	for s in scales.size():
		for state in 3:
			for c in TankPalette.COLORS.size():
				var view := TankView.new()
				view.setup(TankPalette.COLORS[c], config)
				var tank := TankState.new()
				tank.place(0.0, 0.0, -PI / 4.0)
				if state == 1:
					view.fire()
				view.refresh(tank, 1.0, 0.02)
				view.shield.visible = state == 2
				var holder := Node2D.new()
				holder.scale = Vector2.ONE * CELL_PX * scales[s]
				holder.position = Vector2(
					70.0 + c * 105.0,
					tops[s] + state * maxf(110.0 * scales[s], 28.0) + 40.0 * scales[s]
				)
				holder.add_child(view)
				parent.add_child(holder)
