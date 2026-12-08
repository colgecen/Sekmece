class_name ScreenShake
extends RefCounted
## Kısa, azalan ekran sarsıntısı (TANKS §5). Kaymayı hücre biriminde verir; kozmetiktir.

## Titreşim hızları (rad/sn); iki eksen farklı olsun ki daire çizmesin.
const RATE_X: float = 95.0
const RATE_Y: float = 131.0

var _duration: float = 0.0
var _amplitude: float = 0.0
var _left: float = 0.0


func _init(config: Config) -> void:
	_duration = config.get_float("effects.shake_duration")
	_amplitude = config.get_float("effects.shake_amplitude")


func start() -> void:
	_left = _duration


func stop() -> void:
	_left = 0.0


func active() -> bool:
	return _left > 0.0


## Süreyi ilerletir ve bu karenin kaymasını döner (bitince sıfır).
func advance(delta: float) -> Vector2:
	_left = maxf(_left - delta, 0.0)
	if _left <= 0.0:
		return Vector2.ZERO
	var strength := _amplitude * (_left / _duration) / sqrt(2.0)
	var time := _duration - _left
	return Vector2(sin(time * RATE_X + 1.0), cos(time * RATE_Y)) * strength
