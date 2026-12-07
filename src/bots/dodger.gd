class_name Dodger
extends RefCounted
## Yakındaki mermilere göre bir hareketin güvenli olup olmadığı (BOTS §2.1-2.2). Klasik
## kontrolün hareketleri, çekirdeğin tank fiziğiyle kısa bir ileri benzetimle denenir.

## Aynı anda hesaba katılan en çok tehdit (en yakından geçecek olanlar).
const MOST: int = 8
## Yolu bundan uzaktan geçen mermi tehdit sayılmaz (hücre): bot bu sürede en çok bu kadar yürür.
const REACH: float = 1.6
## Başka tanka bundan yakına yürünemez (merkezler arası, hücre).
const TANK_GAP: float = 0.38
## Benzetim adımı (sn) ve en uzun ileri bakış.
const SAMPLE: float = 0.075
const LOOK: float = 1.2
## Gövde kutusuna mermi yarıçapı ve bu pay eklenir (hücre).
const SPARE: float = 0.03
## Denenen hareketler: [dönüş, gaz]. İlki beklemek.
const MOVES: Array[Vector2i] = [
	Vector2i(0, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
	Vector2i(-1, 1),
	Vector2i(1, 1),
	Vector2i(-1, -1),
	Vector2i(1, -1),
	Vector2i(-1, 0),
	Vector2i(1, 0),
]

## Son collect() ile bulunan tehdit sayısı.
var count: int = 0
## Toplanan tehditler arasında tankın kendi mermisi var mı.
var has_own: bool = false
## Son choose() sonucu.
var turn: int = 0
var thrust: int = 0

var _physics: TankPhysics
var _ghost: TankState = TankState.new()
var _input: InputFrame = InputFrame.new()
var _slots: PackedInt32Array = PackedInt32Array()
var _owned: PackedByteArray = PackedByteArray()
var _grace_left: PackedFloat64Array = PackedFloat64Array()
# Tehdidin yolunun tanka en yakın geçişi (uzaklığın karesi).
var _closest: PackedFloat64Array = PackedFloat64Array()


func _init(config: Config) -> void:
	_physics = TankPhysics.from_config(config)
	_slots.resize(MOST)
	_owned.resize(MOST)
	_grace_left.resize(MOST)
	_closest.resize(MOST)


## `index` tankına `horizon` saniye içinde ulaşabilecek mermileri toplar.
func collect(
	sim: Simulation, forecast: BulletForecast, index: int, horizon: float, grace: float
) -> void:
	count = 0
	has_own = false
	var me := sim.tanks[index]
	var bullets := sim.bullets
	var ahead := minf(horizon, LOOK)
	for i in bullets.count:
		var dx := bullets.x[i] - me.x
		var dy := bullets.y[i] - me.y
		var speed := sqrt(bullets.vx[i] * bullets.vx[i] + bullets.vy[i] * bullets.vy[i])
		var reach := speed * ahead + REACH
		if dx * dx + dy * dy > reach * reach:
			continue
		var slot := forecast.slot_for(sim, i, ahead + SAMPLE)
		var closest := _approach(forecast, slot, me, ahead)
		if closest > REACH * REACH:
			continue
		var k := count
		if count < MOST:
			count += 1
		else:
			k = _farthest()
			if closest >= _closest[k]:
				continue
		_slots[k] = slot
		_closest[k] = closest
		_owned[k] = 1 if bullets.owner[i] == index else 0
		has_own = has_own or _owned[k] != 0
		_grace_left[k] = grace - bullets.age[i] * sim.dt


## Tahmin edilen yolun tankın şimdiki yerine en yakın uzaklığı (karesi).
func _approach(forecast: BulletForecast, slot: int, me: TankState, ahead: float) -> float:
	var best := INF
	var time := 0.0
	forecast.sample(slot, 0.0)
	var from_x := forecast.x
	var from_y := forecast.y
	while time < ahead:
		time = forecast.next_break(slot, time, ahead)
		forecast.sample(slot, time)
		best = minf(
			best, ShotFinder.distance_squared(me.x, me.y, from_x, from_y, forecast.x, forecast.y)
		)
		from_x = forecast.x
		from_y = forecast.y
	return best


func _farthest() -> int:
	var worst := 0
	for k in range(1, MOST):
		if _closest[k] > _closest[worst]:
			worst = k
	return worst


## Bu hareketle ilk isabete kadar geçecek süre; görünürde isabet yoksa INF.
func time_to_hit(
	sim: Simulation,
	forecast: BulletForecast,
	index: int,
	horizon: float,
	move_turn: int,
	move_thrust: int
) -> float:
	var me := sim.tanks[index]
	# Kendi hareketi çekirdeğin tank fiziğiyle, kopya bir tank üzerinde yürütülür.
	_ghost.place(me.x, me.y, me.angle)
	_input.turn = move_turn
	_input.thrust = move_thrust
	var time := 0.0
	var steps := ceili(minf(horizon, LOOK) / SAMPLE)
	var grow := sim.bullets.radius + SPARE
	var along := sim.physics.half_length + grow
	var side := sim.physics.half_width + grow
	for step in steps:
		var x := _ghost.x
		var y := _ghost.y
		if move_turn != 0 or move_thrust != 0:
			_physics.move(_ghost, _input, sim.walls, SAMPLE)
			if _crowded(sim, index, x, y, _ghost.x, _ghost.y):
				_ghost.x = x
				_ghost.y = y
		var next_x := _ghost.x
		var next_y := _ghost.y
		var next_angle := _ghost.angle
		var c := cos(next_angle)
		var s := sin(next_angle)
		for k in count:
			if _owned[k] != 0 and time + SAMPLE <= _grace_left[k]:
				continue
			# Gövdeye göre (yerel çerçevede) merminin bu adımdaki yolu; sekme varsa parça parça.
			var from := time
			var stop := time + SAMPLE
			forecast.sample(_slots[k], from)
			var ax := forecast.x - x
			var ay := forecast.y - y
			while from < stop:
				from = forecast.next_break(_slots[k], from, stop)
				var share := (from - time) / SAMPLE
				forecast.sample(_slots[k], from)
				var bx := forecast.x - lerpf(x, next_x, share)
				var by := forecast.y - lerpf(y, next_y, share)
				if _crosses(
					ax * c + ay * s, ay * c - ax * s, bx * c + by * s, by * c - bx * s, along, side
				):
					return time
				ax = bx
				ay = by
		time += SAMPLE
	return INF


## En geç vurulan (ya da hiç vurulmayan) hareketi turn / thrust'a yazar.
func choose(sim: Simulation, forecast: BulletForecast, index: int, horizon: float) -> void:
	var best := -1.0
	for move in MOVES:
		var safe := time_to_hit(sim, forecast, index, horizon, move.x, move.y)
		if safe > best:
			best = safe
			turn = move.x
			thrust = move.y
			if safe == INF:
				return


## Adım başka bir tanka doğru mu ve onu iyice sıkıştırıyor mu (tanklar iç içe geçemez).
func _crowded(sim: Simulation, index: int, x: float, y: float, to_x: float, to_y: float) -> bool:
	for other in sim.tanks.size():
		var tank := sim.tanks[other]
		if other == index or not tank.alive:
			continue
		var dx := tank.x - to_x
		var dy := tank.y - to_y
		var after := dx * dx + dy * dy
		if after >= TANK_GAP * TANK_GAP:
			continue
		dx = tank.x - x
		dy = tank.y - y
		if after < dx * dx + dy * dy:
			return true
	return false


## (ax, ay)-(bx, by) parçası, merkezdeki (hx, hy) yarı boylu kutuya değiyor mu (dilim testi).
static func _crosses(ax: float, ay: float, bx: float, by: float, hx: float, hy: float) -> bool:
	if (ax > hx and bx > hx) or (ax < -hx and bx < -hx):
		return false
	if (ay > hy and by > hy) or (ay < -hy and by < -hy):
		return false
	var dx := bx - ax
	var dy := by - ay
	var low := 0.0
	var high := 1.0
	if dx != 0.0:
		var first := (-hx - ax) / dx
		var second := (hx - ax) / dx
		low = maxf(low, minf(first, second))
		high = minf(high, maxf(first, second))
	if dy != 0.0:
		var first := (-hy - ay) / dy
		var second := (hy - ay) / dy
		low = maxf(low, minf(first, second))
		high = minf(high, maxf(first, second))
	return low <= high
