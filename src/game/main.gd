extends Node
## Giriş noktası. Şimdilik rastgele tohumlu, varsayılan boyutta bir harita gösterir;
## sabit adım sürücüsü T-033'te `game_root.gd` olarak gelir.


func _ready() -> void:
	# Düşük girdi gecikmesi: olaylar birikmeden, geldikleri anda işlenir (PHYSICS §2).
	Input.use_accumulated_input = false
	RenderingServer.set_default_clear_color(Tokens.BG)

	var config := Config.load_default()
	if not config.is_valid():
		push_error("balance.json geçersiz: %s" % [config.errors])
		get_tree().quit(1)
		return

	var size := MazeSize.from_preset(config, config.get_string("grid.default_size"))
	var ratio := config.get_float_pair("grid.wall_removal_ratio")
	var thickness := config.get_float("grid.wall_thickness")
	# Tohum seçimi çekirdeğin dışındadır: burada gerçek rastgelelik serbest.
	var maze := Maze.from_seed(size, randi(), ratio)

	var view := MazeView.new()
	view.name = "MazeView"
	view.show_walls(MazeWalls.build(maze, thickness), thickness)
	add_child(view)
