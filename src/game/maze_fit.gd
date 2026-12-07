class_name MazeFit
extends RefCounted
## Haritayı verilen alana oranı bozmadan, ortalayarak sığdırır.

## Bir hücrenin piksel boyu (iki eksende aynı).
var scale: float = 1.0
## (0, 0) hücre köşesinin ekrandaki konumu.
var origin: Vector2 = Vector2.ZERO


## Dış duvarlar ızgara çizgisinde ortalıdır, bu yüzden çizilen boy = hücre sayısı + kalınlık.
static func compute(cells: Vector2i, thickness: float, area: Vector2, margin: float) -> MazeFit:
	var fit := MazeFit.new()
	var extent_x := cells.x + thickness
	var extent_y := cells.y + thickness
	fit.scale = minf((area.x - 2.0 * margin) / extent_x, (area.y - 2.0 * margin) / extent_y)
	fit.origin = (area - Vector2(cells) * fit.scale) / 2.0
	return fit
