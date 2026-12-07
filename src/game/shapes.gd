class_name Shapes
extends RefCounted
## Kodla çizilen şekiller için çokgen köşeleri (hücre birimi).

## Kenar yumuşatma çizgisinin kalınlığı (hücre).
const FEATHER: float = 0.006


static func rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


static func circle(center: Vector2, radius: float, segments: int = 24) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in segments:
		points.append(center + Vector2.from_angle(TAU * i / segments) * radius)
	return points


## (0, 0) merkezli `size` boyunda, köşeleri `radius` yuvarlatılmış dikdörtgen.
static func rounded_rect(size: Vector2, radius: float, per_corner: int = 4) -> PackedVector2Array:
	var points := PackedVector2Array()
	var inner := size / 2.0 - Vector2(radius, radius)
	var centers: Array[Vector2] = [
		Vector2(inner.x, inner.y),
		Vector2(-inner.x, inner.y),
		Vector2(-inner.x, -inner.y),
		Vector2(inner.x, -inner.y),
	]
	for corner in 4:
		for i in per_corner + 1:
			var angle := PI / 2.0 * (corner + float(i) / per_corner)
			points.append(centers[corner] + Vector2.from_angle(angle) * radius)
	return points


## Dolgu + aynı renkte ince yumuşatılmış kenar. 2D MSAA Compatibility modunda yoktur
## (ARCHITECTURE R6), kenar bu çizgiyle yumuşatılır.
static func polygon(points: PackedVector2Array, color: Color) -> Polygon2D:
	var node := Polygon2D.new()
	node.polygon = points
	node.color = color
	node.add_child(outline(points, color, FEATHER))
	return node


static func outline(points: PackedVector2Array, color: Color, width: float) -> Line2D:
	var node := Line2D.new()
	node.points = points
	node.closed = true
	node.default_color = color
	node.width = width
	node.antialiased = true
	return node
