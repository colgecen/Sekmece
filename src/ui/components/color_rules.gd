class_name ColorRules
extends RefCounted
## Tank rengi kuralları (TANKS §2): çok koyu renk yükseltilir, benzer renkler ayrıştırılır.

## CIEDE2000 farkı bunun altındaysa iki tank "aynı renkte" sayılır.
const MIN_DELTA: float = 12.0
const MIN_VALUE: float = 0.35


## Zeminle karışmasın diye parlaklık en az MIN_VALUE.
static func clamp_custom(color: Color) -> Color:
	if color.v >= MIN_VALUE:
		return color
	return Color.from_hsv(color.h, color.s, MIN_VALUE)


static func is_washed_out(color: Color) -> bool:
	return color.s < 0.15 and color.v <= 0.9


## Sonradan gelen benzer rengi boştaki ilk palet rengine taşır; değişen sıraları döner.
static func resolve(colors: Array[Color]) -> Array[int]:
	var changed: Array[int] = []
	for i in colors.size():
		if _free_among(colors, i, colors[i]):
			continue
		for index in TankPalette.DEFAULT_ORDER:
			if _free_among(colors, i, TankPalette.COLORS[index]):
				colors[i] = TankPalette.COLORS[index]
				changed.append(i)
				break
	return changed


## `color`, ilk `count` rengin hepsinden yeterince farklı mı?
static func _free_among(colors: Array[Color], count: int, color: Color) -> bool:
	for j in count:
		if delta_e(colors[j], color) < MIN_DELTA:
			return false
	return true


static func delta_e(a: Color, b: Color) -> float:
	return delta_e_lab(_to_lab(a), _to_lab(b))


static func delta_e_lab(first: Array, second: Array) -> float:
	var l1: float = first[0]
	var a1: float = first[1]
	var b1: float = first[2]
	var l2: float = second[0]
	var a2: float = second[1]
	var b2: float = second[2]
	var c_bar := (sqrt(a1 * a1 + b1 * b1) + sqrt(a2 * a2 + b2 * b2)) / 2.0
	var g := 0.5 * (1.0 - sqrt(pow(c_bar, 7) / (pow(c_bar, 7) + pow(25.0, 7))))
	var a1p := (1.0 + g) * a1
	var a2p := (1.0 + g) * a2
	var c1 := sqrt(a1p * a1p + b1 * b1)
	var c2 := sqrt(a2p * a2p + b2 * b2)
	var h1 := fposmod(rad_to_deg(atan2(b1, a1p)), 360.0)
	var h2 := fposmod(rad_to_deg(atan2(b2, a2p)), 360.0)
	var dh := h2 - h1
	if c1 * c2 == 0.0:
		dh = 0.0
	elif dh > 180.0:
		dh -= 360.0
	elif dh < -180.0:
		dh += 360.0
	var d_l := l2 - l1
	var d_c := c2 - c1
	var d_h := 2.0 * sqrt(c1 * c2) * sin(deg_to_rad(dh / 2.0))
	var l_bar := (l1 + l2) / 2.0
	var cp := (c1 + c2) / 2.0
	var h_bar := h1 + h2
	if c1 * c2 != 0.0:
		if absf(h1 - h2) <= 180.0:
			h_bar /= 2.0
		else:
			h_bar = (h_bar + 360.0) / 2.0 if h_bar < 360.0 else (h_bar - 360.0) / 2.0
	var t := (
		1.0
		- 0.17 * cos(deg_to_rad(h_bar - 30.0))
		+ 0.24 * cos(deg_to_rad(2.0 * h_bar))
		+ 0.32 * cos(deg_to_rad(3.0 * h_bar + 6.0))
		- 0.20 * cos(deg_to_rad(4.0 * h_bar - 63.0))
	)
	var s_l := 1.0 + 0.015 * pow(l_bar - 50.0, 2) / sqrt(20.0 + pow(l_bar - 50.0, 2))
	var s_c := 1.0 + 0.045 * cp
	var s_h := 1.0 + 0.015 * cp * t
	var r_t := (
		-2.0
		* sqrt(pow(cp, 7) / (pow(cp, 7) + pow(25.0, 7)))
		* sin(deg_to_rad(60.0 * exp(-pow((h_bar - 275.0) / 25.0, 2))))
	)
	return sqrt(
		pow(d_l / s_l, 2) + pow(d_c / s_c, 2) + pow(d_h / s_h, 2) + r_t * (d_c / s_c) * (d_h / s_h)
	)


## sRGB -> CIE Lab (D65).
static func _to_lab(color: Color) -> Array:
	var linear := color.srgb_to_linear()
	var x := (0.4124 * linear.r + 0.3576 * linear.g + 0.1805 * linear.b) / 0.95047
	var y := 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
	var z := (0.0193 * linear.r + 0.1192 * linear.g + 0.9505 * linear.b) / 1.08883
	var fx := _lab_curve(x)
	var fy := _lab_curve(y)
	var fz := _lab_curve(z)
	return [116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)]


static func _lab_curve(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
