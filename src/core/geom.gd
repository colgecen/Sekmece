class_name Geom
extends RefCounted
## Çarpışma geometrisi (PHYSICS §4-§7). Sonuçlar alanlara yazılır: tick içinde bellek ayrılmaz.
## Her sayı 64-bit float'tır; Vector2 (32-bit) kullanılmaz.

## Bu derinliğin altındaki bindirme temas sayılır, çakışma değil.
const EPS: float = 1e-9

## sweep_circle_aabb sonucu: yolun hangi kesrinde (0..1) ve yüzey normali.
var t: float = 0.0
var nx: float = 0.0
var ny: float = 0.0
## overlap_* sonucu: birinci şekli ayıran en kısa itme.
var push_x: float = 0.0
var push_y: float = 0.0

var _axes: PackedFloat64Array = PackedFloat64Array()


func _init() -> void:
	_axes.resize(8)


## (px, py) merkezli, r yarıçaplı daire (dx, dy) kadar ilerlerken dikdörtgene çarpar mı?
## Yalnız yaklaşan temas sayılır: d . n >= 0 ise (uzaklaşıyor ya da teğet) false döner.
## r = 0 ile düz ışın testi olur.
func sweep_circle_aabb(
	px: float, py: float, dx: float, dy: float, r: float, x0: float, y0: float, x1: float, y1: float
) -> bool:
	# 1) r kadar şişirilmiş dikdörtgene dilim (slab) yöntemiyle giriş zamanı.
	var near_x := -INF
	var far_x := INF
	if dx != 0.0:
		var a := (x0 - r - px) / dx
		var b := (x1 + r - px) / dx
		near_x = minf(a, b)
		far_x = maxf(a, b)
	elif px <= x0 - r or px >= x1 + r:
		return false
	var near_y := -INF
	var far_y := INF
	if dy != 0.0:
		var a := (y0 - r - py) / dy
		var b := (y1 + r - py) / dy
		near_y = minf(a, b)
		far_y = maxf(a, b)
	elif py <= y0 - r or py >= y1 + r:
		return false
	var enter := maxf(near_x, near_y)
	var leave := minf(far_x, far_y)
	if enter > leave or leave < 0.0 or enter > 1.0:
		return false

	# 2) Giriş noktası köşe karesindeyse şişirilmiş şekil orada yuvarlaktır.
	var start := maxf(enter, 0.0)
	var qx := px + dx * start
	var qy := py + dy * start
	var cx := clampf(qx, x0, x1)
	var cy := clampf(qy, y0, y1)
	if qx != cx and qy != cy:
		return _sweep_corner(px, py, dx, dy, r, cx, cy)

	if enter >= 0.0:
		t = enter
		if near_x > near_y:
			nx = -signf(dx)
			ny = 0.0
		else:
			nx = 0.0
			ny = -signf(dy)
	else:
		t = 0.0
		_nearest_face(px, py, x0, y0, x1, y1)
	return dx * nx + dy * ny < 0.0


## Döndürülmüş dikdörtgen (merkez, yön kosinüs/sinüsü, yarı boylar) dikdörtgenle çakışıyor mu?
## Çakışıyorsa push_x/push_y döndürülmüş dikdörtgeni dışarı çıkarır. Eşitlikte duvar ekseni seçilir.
func overlap_obb_aabb(
	cx: float,
	cy: float,
	cos_a: float,
	sin_a: float,
	half_l: float,
	half_w: float,
	x0: float,
	y0: float,
	x1: float,
	y1: float
) -> bool:
	var bhx := (x1 - x0) * 0.5
	var bhy := (y1 - y0) * 0.5
	var rx := cx - (x0 + bhx)
	var ry := cy - (y0 + bhy)
	var abs_cos := absf(cos_a)
	var abs_sin := absf(sin_a)

	# Dünya X ekseni
	var depth := abs_cos * half_l + abs_sin * half_w + bhx - absf(rx)
	if depth <= EPS:
		return false
	var best := depth
	push_x = depth if rx >= 0.0 else -depth
	push_y = 0.0
	# Dünya Y ekseni
	depth = abs_sin * half_l + abs_cos * half_w + bhy - absf(ry)
	if depth <= EPS:
		return false
	if depth < best:
		best = depth
		push_x = 0.0
		push_y = depth if ry >= 0.0 else -depth
	# Tankın boy ekseni (cos, sin)
	var along := rx * cos_a + ry * sin_a
	depth = half_l + abs_cos * bhx + abs_sin * bhy - absf(along)
	if depth <= EPS:
		return false
	if depth < best - EPS:
		best = depth
		var signed := depth if along >= 0.0 else -depth
		push_x = cos_a * signed
		push_y = sin_a * signed
	# Tankın en ekseni (-sin, cos)
	var across := ry * cos_a - rx * sin_a
	depth = half_w + abs_sin * bhx + abs_cos * bhy - absf(across)
	if depth <= EPS:
		return false
	if depth < best - EPS:
		var signed := depth if across >= 0.0 else -depth
		push_x = -sin_a * signed
		push_y = cos_a * signed
	return true


## Eş boyutlu iki döndürülmüş dikdörtgen (iki tank). İtme birinciyi (A) ikinciden uzaklaştırır.
func overlap_obb_obb(
	ax: float,
	ay: float,
	a_cos: float,
	a_sin: float,
	bx: float,
	by: float,
	b_cos: float,
	b_sin: float,
	half_l: float,
	half_w: float
) -> bool:
	_axes[0] = a_cos
	_axes[1] = a_sin
	_axes[2] = -a_sin
	_axes[3] = a_cos
	_axes[4] = b_cos
	_axes[5] = b_sin
	_axes[6] = -b_sin
	_axes[7] = b_cos
	var best := INF
	for i in 4:
		var axis_x := _axes[i * 2]
		var axis_y := _axes[i * 2 + 1]
		var reach := (
			half_l * absf(a_cos * axis_x + a_sin * axis_y)
			+ half_w * absf(a_cos * axis_y - a_sin * axis_x)
			+ half_l * absf(b_cos * axis_x + b_sin * axis_y)
			+ half_w * absf(b_cos * axis_y - b_sin * axis_x)
		)
		var distance := (ax - bx) * axis_x + (ay - by) * axis_y
		var depth := reach - absf(distance)
		if depth <= EPS:
			return false
		if depth < best - EPS:
			best = depth
			var signed := depth if distance >= 0.0 else -depth
			push_x = axis_x * signed
			push_y = axis_y * signed
	return true


## Köşe noktası (cx, cy) çevresindeki r yarıçaplı daireye ışın.
func _sweep_corner(
	px: float, py: float, dx: float, dy: float, r: float, cx: float, cy: float
) -> bool:
	var fx := px - cx
	var fy := py - cy
	var c := fx * fx + fy * fy - r * r
	var half_b := fx * dx + fy * dy
	if c <= 0.0:
		t = 0.0
	else:
		var a := dx * dx + dy * dy
		var disc := half_b * half_b - a * c
		if half_b >= 0.0 or disc < 0.0:
			return false
		var root := (-half_b - sqrt(disc)) / a
		if root > 1.0:
			return false
		t = maxf(root, 0.0)
	var ox := fx + dx * t
	var oy := fy + dy * t
	var length := sqrt(ox * ox + oy * oy)
	if length == 0.0:
		return false
	nx = ox / length
	ny = oy / length
	return dx * nx + dy * ny < 0.0


## Zaten temasta ya da içerideyken en yakın (ya da aşılmış) yüzün normali.
func _nearest_face(px: float, py: float, x0: float, y0: float, x1: float, y1: float) -> void:
	var best := px - x0
	nx = -1.0
	ny = 0.0
	if x1 - px < best:
		best = x1 - px
		nx = 1.0
	if py - y0 < best:
		best = py - y0
		nx = 0.0
		ny = -1.0
	if y1 - py < best:
		nx = 0.0
		ny = 1.0
