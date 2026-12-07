class_name MazePreview
extends Control
## Küçük labirent çizimi: menü arka planı ve maç ayarı önizlemesi. Alanına sığdırılır.

var color: Color = Tokens.WALL

var _walls: MazeWalls
var _thickness: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func show_map(config: Config, size_cells: Vector2i, seed_value: int) -> void:
	var maze := Maze.from_seed(
		size_cells, seed_value, config.get_float_pair("grid.wall_removal_ratio")
	)
	_thickness = config.get_float("grid.wall_thickness")
	_walls = MazeWalls.build(maze, _thickness)
	queue_redraw()


func walls() -> MazeWalls:
	return _walls


func _draw() -> void:
	if _walls == null:
		return
	var fit := MazeFit.compute(Vector2i(_walls.width, _walls.height), _thickness, size, 0.0)
	for i in _walls.count:
		var corner := Vector2(_walls.min_x[i], _walls.min_y[i])
		var extent := Vector2(_walls.max_x[i], _walls.max_y[i]) - corner
		draw_rect(Rect2(fit.origin + corner * fit.scale, extent * fit.scale), color)
