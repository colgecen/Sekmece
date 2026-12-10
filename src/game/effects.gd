class_name Effects
extends Node2D
## Kısa ömürlü kozmetik efektler (TANKS §4). Havuzludur; yalnız canlı efekt varken çizilir.
## Çekirdeğe dokunmaz.

const CAPACITY: int = 64
const SMOKE_TIME: float = 0.5

var active: int = 0

var _x: PackedFloat64Array = PackedFloat64Array()
var _y: PackedFloat64Array = PackedFloat64Array()
var _dir: PackedFloat64Array = PackedFloat64Array()
var _age: PackedFloat64Array = PackedFloat64Array()
var _next: int = 0


func _init() -> void:
	_x.resize(CAPACITY)
	_y.resize(CAPACITY)
	_dir.resize(CAPACITY)
	_age.resize(CAPACITY)
	_age.fill(INF)


## Namludan çıkan duman; `direction` atış açısı.
func smoke(x: float, y: float, direction: float) -> void:
	_x[_next] = x
	_y[_next] = y
	_dir[_next] = direction
	_age[_next] = 0.0
	_next = (_next + 1) % CAPACITY
	active = mini(active + 1, CAPACITY)
	queue_redraw()


func clear() -> void:
	_age.fill(INF)
	active = 0
	queue_redraw()


func refresh(delta: float) -> void:
	if active == 0:
		return
	active = 0
	for i in CAPACITY:
		_age[i] += delta
		if _age[i] < SMOKE_TIME:
			active += 1
	queue_redraw()


## Duman temaya uyar: koyu zeminde açık gri, açık zeminde koyu gri.
static func smoke_color(alpha: float) -> Color:
	return Color(Tokens.smoke(), alpha)


func _draw() -> void:
	for i in CAPACITY:
		if _age[i] >= SMOKE_TIME:
			continue
		var grown := _age[i] / SMOKE_TIME
		var forward := Vector2.from_angle(_dir[i])
		var at := Vector2(_x[i], _y[i])
		# Üç daire: ileri doğru yayılıp büyür ve solar.
		for puff in 3:
			var offset := forward * (0.03 + 0.1 * grown) * (puff + 1) * 0.6
			var radius := 0.02 + 0.04 * grown + 0.008 * puff
			draw_circle(at + offset, radius, smoke_color(0.35 * (1.0 - grown)))
