class_name TankPattern
extends Node2D
## Kulenin üstünde renkten bağımsız desen (renk körü oyuncular için). Kuleyle döner.
## 1-3 nokta, halka, çizgi, artı, üçgen, kare.

## Kule kubbesinin merkezi ve desenin sığması gereken yarıçap (TANKS §1).
const CENTRE := Vector2(-0.01, 0.0)
const REACH: float = 0.06
const WIDTH: float = 0.012
const DOT: float = 0.016
const COUNT: int = 8

var index: int = 0
var ink: Color = Color.WHITE


## Desenin çizim emri: {"kind": ..., "points": köşe ya da merkezler (hücre)}.
static func shape(number: int) -> Dictionary:
	var c := CENTRE
	match number % COUNT:
		0:
			return {"kind": "dots", "points": PackedVector2Array([c])}
		1:
			return {
				"kind": "dots",
				"points": PackedVector2Array([c + Vector2(0, -0.03), c + Vector2(0, 0.03)])
			}
		2:
			return {
				"kind": "dots",
				"points":
				PackedVector2Array(
					[c + Vector2(0.03, 0), c + Vector2(-0.02, -0.03), c + Vector2(-0.02, 0.03)]
				)
			}
		3:
			return {"kind": "ring", "points": PackedVector2Array([c, c + Vector2(0.04, 0)])}
		4:
			return {
				"kind": "lines",
				"points": PackedVector2Array([c + Vector2(0, -0.055), c + Vector2(0, 0.055)])
			}
		5:
			return {
				"kind": "lines",
				"points":
				PackedVector2Array(
					[
						c + Vector2(0, -0.05),
						c + Vector2(0, 0.05),
						c + Vector2(-0.05, 0),
						c + Vector2(0.05, 0)
					]
				)
			}
		6:
			return {
				"kind": "loop",
				"points":
				PackedVector2Array(
					[c + Vector2(0.05, 0), c + Vector2(-0.035, -0.04), c + Vector2(-0.035, 0.04)]
				)
			}
		_:
			return {
				"kind": "loop",
				"points":
				PackedVector2Array(
					[
						c + Vector2(-0.04, -0.04),
						c + Vector2(0.04, -0.04),
						c + Vector2(0.04, 0.04),
						c + Vector2(-0.04, 0.04)
					]
				)
			}


func show_pattern(number: int, fill: Color) -> void:
	index = number
	ink = TankMarks.ink_on(fill)
	queue_redraw()


func _draw() -> void:
	var drawing := shape(index)
	var points: PackedVector2Array = drawing.points
	match drawing.kind:
		"dots":
			for point in points:
				draw_circle(point, DOT, ink)
		"ring":
			draw_arc(points[0], points[0].distance_to(points[1]), 0.0, TAU, 24, ink, WIDTH, true)
		"lines":
			for i in range(0, points.size(), 2):
				draw_line(points[i], points[i + 1], ink, WIDTH, true)
		"loop":
			var closed := points.duplicate()
			closed.append(points[0])
			draw_polyline(closed, ink, WIDTH, true)
