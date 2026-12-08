class_name MazeView
extends Node2D
## Duvarları hücre biriminde çizer; ekrana sığdırma düğümün konum ve ölçeğiyle yapılır.

var walls: MazeWalls
## Üstte arayüze ayrılan boşluk (px).
var top_inset: float = 0.0

var _thickness: float = 0.0
# Sığdırılmış konum ve üstüne binen sarsıntı (hücre).
var _origin: Vector2 = Vector2.ZERO
var _shake: Vector2 = Vector2.ZERO


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func show_walls(new_walls: MazeWalls, thickness: float) -> void:
	walls = new_walls
	_thickness = thickness
	if is_inside_tree():
		_fit_to_viewport()
	queue_redraw()


## Haritayı `offset` hücre kaydırır (sıfır: yerinde).
func set_shake(offset: Vector2) -> void:
	_shake = offset
	position = _origin + offset * scale


## Ekran noktasının hücre koordinatı; sarsıntıdan etkilenmez (nişan titremesin).
func cell_at(screen: Vector2) -> Vector2:
	return (screen - _origin) / scale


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
	var area := get_viewport_rect().size - Vector2(0.0, top_inset)
	var margin := Tokens.SPACE_L if top_inset == 0.0 else Tokens.SPACE_M
	var fit := MazeFit.compute(Vector2i(walls.width, walls.height), _thickness, area, margin)
	_origin = fit.origin + Vector2(0.0, top_inset)
	scale = Vector2(fit.scale, fit.scale)
	position = _origin + _shake * scale
