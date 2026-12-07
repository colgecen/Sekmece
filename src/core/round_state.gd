class_name RoundState
extends RefCounted
## Tur bitiş kuralı (SPEC §4): en çok bir tank kalınca son ölümden sonra kısa bir süre oynanır,
## sonra o an hayatta olan kazanır. Kimse kalmadıysa berabere. Hayatta kalan bu sürede ölürse
## süre yeniden başlar ve tur berabere biter.

## Biten turun kazananı; berabere ya da henüz bitmediyse -1.
var winner: int = -1
var finished: bool = false

var _end_ticks: int = 0
var _threshold: int = 1
var _countdown: int = -1
var _alive: int = 0


## `time_scale`: bitiş sırasında oyunun oynatılacağı hız; süre gerçek saniye cinsinden sabit kalır.
func _init(config: Config, tank_count: int, time_scale: float) -> void:
	set_time_scale(config, time_scale)
	# Tek tanklı turda (rakipsiz) tur ancak o da ölünce biter.
	_threshold = 1 if tank_count >= 2 else 0


## Oynatma hızı değişirse (ayar) bitiş süresi yine aynı gerçek süre kadar kalır.
func set_time_scale(config: Config, time_scale: float) -> void:
	var seconds := config.get_float("round.end_delay")
	var ticks := maxi(roundi(seconds * time_scale * config.get_int("sim.tick_hz")), 1)
	if _countdown > 0:
		_countdown = maxi(roundi(float(_countdown) * ticks / _end_ticks), 1)
	_end_ticks = ticks


## Bitiş süresi işliyor mu (ağır çekim bu sırada uygulanır).
func is_ending() -> bool:
	return _countdown >= 0 and not finished


## Her sim adımından sonra çağrılır; turun bittiği adımda bir kez true döner.
func update(sim: Simulation) -> bool:
	if finished:
		return false
	var alive := sim.alive_count()
	if alive > _threshold:
		return false
	if _countdown < 0 or alive < _alive:
		_countdown = _end_ticks
	_alive = alive
	_countdown -= 1
	if _countdown > 0:
		return false
	finished = true
	for i in sim.tanks.size():
		if sim.tanks[i].alive:
			winner = i
	return true
