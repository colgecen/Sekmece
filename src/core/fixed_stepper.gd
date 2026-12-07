class_name FixedStepper
extends RefCounted
## Değişken kare süresini sabit adımlara çevirir (PHYSICS §2). Ağır çekim yalnız birikimi
## ölçekler; adım boyu sabit kaldığından sonuçlar değişmez.

## Kayan nokta payı: 1/60'lık kare tam iki adım etsin, 1-3-1 diye titremesin.
const EPSILON: float = 1e-9

var dt: float = 0.0
var max_steps: int = 0

var _accumulated: float = 0.0


func _init(tick_hz: int, max_steps_per_frame: int) -> void:
	dt = 1.0 / tick_hz
	max_steps = max_steps_per_frame


## Bu karede kaç sabit adım atılacağını döner.
func advance(frame_delta: float, time_scale: float = 1.0) -> int:
	# Çok uzun kare (takılma, odak kaybı) kırpılır: sarmal ve sıçrama olmaz.
	_accumulated += minf(frame_delta * time_scale, max_steps * dt)
	var steps := 0
	while _accumulated >= dt - EPSILON and steps < max_steps:
		_accumulated -= dt
		steps += 1
	return steps


## Son adımdan sonra geçen sürenin adıma oranı: çizimde ara değerleme için.
func alpha() -> float:
	return clampf(_accumulated / dt, 0.0, 1.0)
