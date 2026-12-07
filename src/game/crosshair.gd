class_name Crosshair
extends Node2D
## Fare modunda küçük nişan imleci (CONTROLS §2.3). Piksel biriminde, bir kez çizilir.


func _draw() -> void:
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(direction * 4.0, direction * 10.0, Tokens.TEXT, 2.0)
