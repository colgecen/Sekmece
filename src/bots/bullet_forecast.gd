class_name BulletForecast
extends RefCounted
## Havadaki mermilerin gelecek yolu (BOTS §2.1). Her mermi bir kez izlenir ve botlar paylaşır:
## duvarlar değişmediği için yol yalnız ileri doğru uzatılır. Saklanan sekme noktalarıdır;
## arası düz çizgidir.

## Aynı anda hatırlanan mermi (kimlik buna göre yuvalanır).
const SLOTS: int = 1024
## Mermi başına saklanan en çok sekme noktası. Dolunca geçmişte kalanlar atılır.
const LEGS: int = 24
## Gerçek konum tahminden bu kadar saptıysa (kalkan yansıtmış) yol yeniden kurulur (hücre).
const STALE: float = 0.05

## Son sample() sonucu.
var x: float = 0.0
var y: float = 0.0

var _tracer: BulletTracer
var _dt: float = 0.0
# "Şimdi", saniye (sample() zamanları buna göredir).
var _now: float = 0.0
var _id: PackedInt32Array = PackedInt32Array()
var _count: PackedInt32Array = PackedInt32Array()
# Yolun hesaplandığı son an ve oradaki durum.
var _end: PackedFloat64Array = PackedFloat64Array()
var _end_x: PackedFloat64Array = PackedFloat64Array()
var _end_y: PackedFloat64Array = PackedFloat64Array()
var _end_vx: PackedFloat64Array = PackedFloat64Array()
var _end_vy: PackedFloat64Array = PackedFloat64Array()
# Parça başlangıçları: zaman, konum, hız.
var _t: PackedFloat64Array = PackedFloat64Array()
var _px: PackedFloat64Array = PackedFloat64Array()
var _py: PackedFloat64Array = PackedFloat64Array()
var _vx: PackedFloat64Array = PackedFloat64Array()
var _vy: PackedFloat64Array = PackedFloat64Array()
# Yuvanın en son denetlendiği tick: aynı tick'te diğer botlar yeniden denetlemez.
var _seen: PackedInt32Array = PackedInt32Array()


func _init(config: Config, walls: MazeWalls) -> void:
	_tracer = BulletTracer.new(config, walls)
	_dt = 1.0 / config.get_int("sim.tick_hz")
	_id.resize(SLOTS)
	_id.fill(-1)
	_seen.resize(SLOTS)
	_seen.fill(-1)
	_count.resize(SLOTS)
	_end.resize(SLOTS)
	_end_x.resize(SLOTS)
	_end_y.resize(SLOTS)
	_end_vx.resize(SLOTS)
	_end_vy.resize(SLOTS)
	_t.resize(SLOTS * LEGS)
	_px.resize(SLOTS * LEGS)
	_py.resize(SLOTS * LEGS)
	_vx.resize(SLOTS * LEGS)
	_vy.resize(SLOTS * LEGS)


## `i` numaralı merminin yolunu şimdiden `horizon` saniye ilerisine kadar hazırlar.
func slot_for(sim: Simulation, i: int, horizon: float) -> int:
	_now = sim.tick * _dt
	var bullets := sim.bullets
	var slot := bullets.id[i] % SLOTS
	var fresh := _id[slot] != bullets.id[i]
	if not fresh and _seen[slot] == sim.tick and _end[slot] >= _now + horizon:
		return slot
	_seen[slot] = sim.tick
	if not fresh and _end[slot] >= _now:
		sample(slot, 0.0)
		var dx := x - bullets.x[i]
		var dy := y - bullets.y[i]
		fresh = dx * dx + dy * dy > STALE * STALE
	if fresh or _end[slot] < _now:
		_id[slot] = bullets.id[i]
		_count[slot] = 0
		_end[slot] = _now
		_end_x[slot] = bullets.x[i]
		_end_y[slot] = bullets.y[i]
		_end_vx[slot] = bullets.vx[i]
		_end_vy[slot] = bullets.vy[i]
		_add_leg(slot)
	_extend(slot, _now + horizon, bullets.radius_of(i))
	return slot


## Şimdiden `ahead` saniye sonraki konumu x, y'ye yazar.
func sample(slot: int, ahead: float) -> void:
	var time := _now + ahead
	var base := slot * LEGS
	var leg := _count[slot] - 1
	while leg > 0 and _t[base + leg] > time:
		leg -= 1
	var k := base + leg
	var past := minf(time, _end[slot]) - _t[k]
	x = _px[k] + _vx[k] * past
	y = _py[k] + _vy[k] * past


## Yolun (`px`, `py`) noktasına şimdiden `until` saniyeye kadarki en yakın uzaklığı (karesi).
func approach(slot: int, px: float, py: float, until: float) -> float:
	sample(slot, 0.0)
	var from_x := x
	var from_y := y
	var best := INF
	var base := slot * LEGS
	for leg in range(1, _count[slot]):
		var time := _t[base + leg] - _now
		if time <= 0.0:
			continue
		if time >= until:
			break
		var near := ShotFinder.distance_squared(
			px, py, from_x, from_y, _px[base + leg], _py[base + leg]
		)
		best = minf(best, near)
		from_x = _px[base + leg]
		from_y = _py[base + leg]
	sample(slot, until)
	return minf(best, ShotFinder.distance_squared(px, py, from_x, from_y, x, y))


## `after` anından sonraki ilk sekme anı (şimdiye göre, sn); `until`'dan önce yoksa `until`.
## Düz çizgi varsayımı yalnız iki sekme arasında doğrudur.
func next_break(slot: int, after: float, until: float) -> float:
	var base := slot * LEGS
	for leg in range(1, _count[slot]):
		var time := _t[base + leg] - _now
		if time > after + 1e-9:
			return minf(time, until)
	return until


func _add_leg(slot: int) -> void:
	var k := slot * LEGS + _count[slot]
	_t[k] = _end[slot]
	_px[k] = _end_x[slot]
	_py[k] = _end_y[slot]
	_vx[k] = _end_vx[slot]
	_vy[k] = _end_vy[slot]
	_count[slot] += 1


## Bitmiş (bir sonraki sekmesi de geçmişte kalan) parçaları atar.
func _forget_past(slot: int) -> void:
	var base := slot * LEGS
	var first := 0
	while first < _count[slot] - 1 and _t[base + first + 1] <= _now:
		first += 1
	if first == 0:
		return
	for leg in range(first, _count[slot]):
		var from := base + leg
		var to := from - first
		_t[to] = _t[from]
		_px[to] = _px[from]
		_py[to] = _py[from]
		_vx[to] = _vx[from]
		_vy[to] = _vy[from]
	_count[slot] -= first


func _extend(slot: int, until: float, radius: float) -> void:
	@warning_ignore("integer_division")
	var half := LEGS / 2
	if _count[slot] > half:
		_forget_past(slot)
	if _end[slot] >= until or _count[slot] >= LEGS:
		return
	_tracer.radius = radius
	_tracer.start(_end_x[slot], _end_y[slot], _end_vx[slot], _end_vy[slot])
	while _end[slot] < until and _count[slot] < LEGS:
		_end[slot] += _tracer.leg(until - _end[slot])
		_end_x[slot] = _tracer.x
		_end_y[slot] = _tracer.y
		_end_vx[slot] = _tracer.vx
		_end_vy[slot] = _tracer.vy
		if _tracer.bounced:
			_add_leg(slot)
