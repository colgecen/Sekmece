class_name MazeView
extends Node2D
## Duvarları hücre biriminde çizer; ekrana sığdırma düğümün konum ve ölçeğiyle yapılır.

var walls: MazeWalls

var _thickness: float = 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func show_walls(new_walls: MazeWalls, thickness: float) -> void:
	walls = new_walls
	_thickness = thickness
	if is_inside_tree():
		_fit_to_viewport()
	queue_redraw()


func _draw() -> void:
	if walls == null:
		return
	for i in walls.count:
		var corner := Vector2(walls.min_x[i], walls.min_y[i])
		var size := Vector2(walls.max_x[i], walls.max_y[i]) - corner
		draw_rect(Rect2(corner, size), Tokens.WALL)


func _fit_to_viewport() -> void:
	if walls == null:
		return
	var fit := MazeFit.compute(
		Vector2i(walls.width, walls.height), _thickness, get_viewport_rect().size, Tokens.SPACE_L
	)
	position = fit.origin
	scale = Vector2(fit.scale, fit.scale)
