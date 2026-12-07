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
## Tehdit başına yol noktası (adımlar + sekmeler).
const POINTS: int = 40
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
# Toplanan tehditlerin yolu (POINTS aralıklı): bir kez çıkarılır, bütün hareketler paylaşır.
var _times: PackedFloat64Array = PackedFloat64Array()
var _xs: PackedFloat64Array = PackedFloat64Array()
var _ys: PackedFloat64Array = PackedFloat64Array()
var _points: PackedInt32Array = PackedInt32Array()
var _cursor: PackedInt32Array = PackedInt32Array()
# Yakındaki diğer tanklar (benzetimde engel).
var _near: PackedInt32Array = PackedInt32Array()
var _near_count: int = 0
var _forecast: BulletForecast
var _until: float = 0.0


func _init(config: Config) -> void:
	_physics = TankPhysics.from_config(config)
	_slots.resize(MOST)
	_owned.resize(MOST)
	_grace_left.resize(MOST)
	_closest.resize(MOST)
	_times.resize(MOST * POINTS)
	_xs.resize(MOST * POINTS)
	_ys.resize(MOST * POINTS)
	_points.resize(MOST)
	_cursor.resize(MOST)
	_near.resize(BulletPool.MAX_OWNERS)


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
		var closest := forecast.approach(slot, me.x, me.y, ahead)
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
	# Yol ancak bir hareket gerçekten ulaşabilirse çıkarılır (time_to_hit).
	_forecast = forecast
	_until = ceilf(ahead / SAMPLE) * SAMPLE
	for k in count:
		_points[k] = 0
	_near_count = 0
	for other in sim.tanks.size():
		var tank := sim.tanks[other]
		var gap := Vector2(tank.x - me.x, tank.y - me.y)
		if other != index and tank.alive and gap.length_squared() < REACH * REACH:
			_near[_near_count] = other
			_near_count += 1


## `k` tehdidinin yolunu her adımda ve her sekmede bir nokta olarak yazar.
func _write_path(k: int) -> void:
	var forecast := _forecast
	var until := _until
	var slot := _slots[k]
	var time := 0.0
	var mark := SAMPLE
	var base := k * POINTS
	var written := 0
	while written < POINTS:
		forecast.sample(slot, time)
		_times[base + written] = time
		_xs[base + written] = forecast.x
		_ys[base + written] = forecast.y
		written += 1
		if time >= until - 1e-9:
			break
		var next := forecast.next_break(slot, time, mark)
		time = next
		if next >= mark - 1e-9:
			mark += SAMPLE
	_points[k] = written


func _farthest() -> int:
	var worst := 0
	for k in range(1, MOST):
		if _closest[k] > _closest[worst]:
			worst = k
	return worst


## Bu hareketle ilk isabete kadar geçecek süre; görünürde isabet yoksa INF.
## Son collect() ile toplanan tehditlere bakar.
func time_to_hit(sim: Simulation, index: int, move_turn: int, move_thrust: int) -> float:
	var me := sim.tanks[index]
	# Kendi hareketi çekirdeğin tank fiziğiyle, kopya bir tank üzerinde yürütülür.
	_ghost.place(me.x, me.y, me.angle)
	_input.turn = move_turn
	_input.thrust = move_thrust
	var grow := sim.bullets.radius + SPARE
	var along := sim.physics.half_length + grow
	var side := sim.physics.half_width + grow
	# Bu hareketle gövdenin uzanabileceği yerden uzak geçen mermi hesaba katılmaz.
	var travel := absi(move_thrust) * sim.physics.speed_forward * _until
	var reach := travel + along + side
	var relevant := 0
	for k in count:
		_cursor[k] = 1
		if _closest[k] > reach * reach:
			_cursor[k] = POINTS
			continue
		if _points[k] == 0:
			_write_path(k)
		relevant += 1
	if relevant == 0:
		return INF
	var time := 0.0
	for step in ceili(_until / SAMPLE - 1e-6):
		var x := _ghost.x
		var y := _ghost.y
		if move_turn != 0 or move_thrust != 0:
			_physics.move(_ghost, _input, sim.walls, SAMPLE)
			if _crowded(sim, x, y, _ghost.x, _ghost.y):
				_ghost.x = x
				_ghost.y = y
		var step_x := _ghost.x - x
		var step_y := _ghost.y - y
		var c := cos(_ghost.angle)
		var s := sin(_ghost.angle)
		var stop := time + SAMPLE + 1e-6
		for k in count:
			var i := _cursor[k]
			var base := k * POINTS
			var skip := _owned[k] != 0 and time + SAMPLE <= _grace_left[k]
			# Gövdeye göre (yerel çerçevede) merminin bu adımdaki yol parçaları.
			while i < _points[k] and _times[base + i] <= stop:
				if not skip:
					var from := (_times[base + i - 1] - time) / SAMPLE
					var to := (_times[base + i] - time) / SAMPLE
					var ax := _xs[base + i - 1] - x - step_x * from
					var ay := _ys[base + i - 1] - y - step_y * from
					var bx := _xs[base + i] - x - step_x * to
					var by := _ys[base + i] - y - step_y * to
					if _crosses(
						ax * c + ay * s,
						ay * c - ax * s,
						bx * c + by * s,
						by * c - bx * s,
						along,
						side
					):
						return time
				i += 1
			_cursor[k] = i
		time += SAMPLE
	return INF


## En geç vurulan (ya da hiç vurulmayan) hareketi turn / thrust'a yazar.
func choose(sim: Simulation, index: int) -> void:
	var best := -1.0
	for move in MOVES:
		var safe := time_to_hit(sim, index, move.x, move.y)
		if safe > best:
			best = safe
			turn = move.x
			thrust = move.y
			if safe == INF:
				return


## Adım başka bir tanka doğru mu ve onu iyice sıkıştırıyor mu (tanklar iç içe geçemez).
func _crowded(sim: Simulation, x: float, y: float, to_x: float, to_y: float) -> bool:
	for n in _near_count:
		var tank := sim.tanks[_near[n]]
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
