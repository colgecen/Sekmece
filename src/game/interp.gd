class_name Interp
extends RefCounted
## Tick'ler arası çizim ara değerlemesi (PHYSICS §2): önceki ve şimdiki durum, alpha ile.


static func position(
	from_x: float, from_y: float, to_x: float, to_y: float, alpha: float
) -> Vector2:
	return Vector2(lerpf(from_x, to_x, alpha), lerpf(from_y, to_y, alpha))


## Açıyı en kısa yoldan karıştırır.
static func angle(from: float, to: float, alpha: float) -> float:
	return lerp_angle(from, to, alpha)
