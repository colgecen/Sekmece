class_name ArrowButton
extends Button
## Yukarı / aşağı ok düğmesi. Yazı tipinde ok karakteri olmadığı için üçgen çizilir.
## Klavye odağı almaz: çarkın kendisi odaklanır.

const HALF_WIDTH: float = 6.0
const HALF_HEIGHT: float = 4.0

var direction: int = 1


func _init(arrow_direction: int) -> void:
	direction = arrow_direction
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(32, 24)


func _draw() -> void:
	var center := size / 2.0
	var tip := Vector2(0.0, -HALF_HEIGHT * direction)
	var base := Vector2(HALF_WIDTH, HALF_HEIGHT * direction)
	draw_colored_polygon(
		PackedVector2Array([center + tip, center + base, center + Vector2(-base.x, base.y)]),
		Tokens.TEXT
	)
