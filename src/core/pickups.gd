class_name Pickups
extends RefCounted
## Silah kutuları (WEAPONS §1). Rastgelelik sim'in tohumlu üretecindendir.
## Kutular 0 .. count-1 aralığındadır; tick içinde bellek ayrılmaz.

## Kutudan çıkabilecek silahlar; boşsa kutu doğmaz ("Sadece Mermi").
var kinds: PackedInt32Array = PackedInt32Array()
## Sıklık ayarı aralığı ölçekler (seyrek 1.6, normal 1.0, sık 0.6).
var interval_scale: float = 1.0

var count: int = 0
var x: PackedFloat64Array = PackedFloat64Array()
var y: PackedFloat64Array = PackedFloat64Array()
var age: PackedInt32Array = PackedInt32Array()
var radius: float = 0.0
## Son verilen silah: ardışık aynı silah çıkmaz.
var last_kind: int = Weapon.Kind.NONE
## Sıradaki kutuya kalan tick (-1: henüz kurulmadı).
var countdown: int = -1
## Tur başındaki maç skorları (tank sırasıyla): kutu geride kalanın yanında doğar.
var scores: PackedInt32Array = PackedInt32Array()

var _shortest: float = 0.0
var _longest: float = 0.0
var _lifetime: int = 0
var _min_tank: float = 0.0
var _min_pickup: float = 0.0
var _retry: int = 0
var _hull_half_length: float = 0.0
var _hull_half_width: float = 0.0
var _near_min: int = 0
var _near_max: int = 0
var _pressure: float = 0.0
# Tank başına yol uzaklığı alanları; yalnız kutu doğarken kurulur.
var _fields: Array[FlowField] = []


func _init(config: Config) -> void:
	var hz := config.get_int("sim.tick_hz")
	var mean := config.get_float("pickups.interval_mean")
	var jitter := config.get_float("pickups.interval_jitter")
	_shortest = maxf(mean - jitter, 0.0) * hz
	_longest = (mean + jitter) * hz
	_lifetime = roundi(config.get_float("pickups.lifetime") * hz)
	_min_tank = config.get_float("pickups.min_dist_from_tank_cells")
	_min_pickup = config.get_float("pickups.min_dist_from_pickup_cells")
	_retry = hz
	_near_min = config.get_int("pickups.near_min_cells")
	_near_max = config.get_int("pickups.near_max_cells")
	_pressure = config.get_float("pickups.pressure_radius")
	for i in BulletPool.MAX_OWNERS:
		_fields.append(FlowField.new())
	interval_scale = config.get_float(
		"pickups.frequency_scale." + config.get_string("pickups.frequency")
	)
	radius = config.get_float("pickups.radius")
	_hull_half_length = config.get_float("tank.hull_length") / 2.0
	_hull_half_width = config.get_float("tank.hull_width") / 2.0
	var capacity := maxi(config.get_int("pickups.max_on_map"), 0)
	x.resize(capacity)
	y.resize(capacity)
	age.resize(capacity)


## Kutu koyar (yer varsa).
func place(at_x: float, at_y: float) -> bool:
	if count >= x.size():
		return false
	x[count] = at_x
	y[count] = at_y
	age[count] = 0
	count += 1
	return true


## Bir tick: yaşlandır, alınanları ver, zamanı geldiyse yeni kutu doğur.
func update(sim: Simulation) -> void:
	var i := count - 1
	while i >= 0:
		age[i] += 1
		var taker := _toucher(sim.tanks, i)
		if taker >= 0 and not kinds.is_empty():
			var kind := _draw_kind(sim.rng)
			sim.events.push(EventQueue.Type.PICKUP, x[i], y[i], taker, kind)
			sim.give_weapon(taker, kind)
			_remove(i)
		elif age[i] > _lifetime:
			_remove(i)
		i -= 1
	_spawn(sim)


func _remove(i: int) -> void:
	var last := count - 1
	x[i] = x[last]
	y[i] = y[last]
	age[i] = age[last]
	count = last


## Kutuya gövdesiyle değen ilk canlı tank; yoksa -1.
func _toucher(tanks: Array[TankState], i: int) -> int:
	for index in tanks.size():
		var tank := tanks[index]
		if not tank.alive:
			continue
		var dx := x[i] - tank.x
		var dy := y[i] - tank.y
		var c := cos(tank.angle)
		var s := sin(tank.angle)
		var out_x := maxf(absf(dx * c + dy * s) - _hull_half_length, 0.0)
		var out_y := maxf(absf(dy * c - dx * s) - _hull_half_width, 0.0)
		if out_x * out_x + out_y * out_y <= radius * radius:
			return index
	return -1


## Eşit olasılıkla, bir öncekinden farklı bir silah.
func _draw_kind(rng: Pcg32) -> int:
	var previous := kinds.find(last_kind)
	if kinds.size() < 2 or previous < 0:
		last_kind = kinds[rng.next_bounded(kinds.size())]
	else:
		var pick := rng.next_bounded(kinds.size() - 1)
		last_kind = kinds[pick + (1 if pick >= previous else 0)]
	return last_kind


func _next_countdown(rng: Pcg32) -> int:
	return roundi((_shortest + (_longest - _shortest) * rng.next_float()) * interval_scale)


func _spawn(sim: Simulation) -> void:
	# Süre yalnız yer varken işler: dolu haritada birikmiş kutu patlaması olmaz.
	if kinds.is_empty() or count >= x.size():
		return
	if countdown < 0:
		countdown = _next_countdown(sim.rng)
	countdown -= 1
	if countdown > 0:
		return
	var target := pick_target(sim)
	if target >= 0:
		_build_fields(sim)
	var free := _count_free(sim, -1, target)
	# Hedefin yanında yer yoksa haritanın herhangi bir yeri.
	if free == 0:
		target = -1
		free = _count_free(sim, -1, target)
	if free == 0:
		countdown = _retry
		return
	_count_free(sim, sim.rng.next_bounded(free), target)
	countdown = _next_countdown(sim.rng)


## Kutunun yanında doğacağı tank: ikiden çok canlıda en düşük skorlu, iki canlıda üstüne en çok
## rakip mermisi gelen (eşitse düşük skorlu). Tek tank ya da hiç yoksa -1.
func pick_target(sim: Simulation) -> int:
	var alive := sim.alive_count()
	if alive < 2:
		return -1
	var best := -1
	var ties := 0
	var best_threat := 0
	var best_score := 0
	for index in sim.tanks.size():
		if not sim.tanks[index].alive:
			continue
		var threat := _threat(sim, index) if alive == 2 else 0
		var score := scores[index] if index < scores.size() else 0
		if best < 0 or threat > best_threat or (threat == best_threat and score < best_score):
			best = index
			best_threat = threat
			best_score = score
			ties = 1
		elif threat == best_threat and score == best_score:
			# Eşitler arasında eşit olasılık (haznede örnekleme).
			ties += 1
			if sim.rng.next_bounded(ties) == 0:
				best = index
	return best


## Tankın yakınındaki rakip mermisi sayısı.
func _threat(sim: Simulation, index: int) -> int:
	var tank := sim.tanks[index]
	var found := 0
	for i in sim.bullets.count:
		if sim.bullets.owner[i] == index:
			continue
		var dx := sim.bullets.x[i] - tank.x
		var dy := sim.bullets.y[i] - tank.y
		if dx * dx + dy * dy <= _pressure * _pressure:
			found += 1
	return found


func _build_fields(sim: Simulation) -> void:
	for index in sim.tanks.size():
		var tank := sim.tanks[index]
		if tank.alive:
			_fields[index].build(sim.walls.maze, Vector2i(floori(tank.x), floori(tank.y)))


## Hücre hedefe yakın ve ona her rakipten daha mı yakın.
func _near_target(sim: Simulation, cell: Vector2i, target: int) -> bool:
	var steps := _fields[target].distance(cell)
	if steps < _near_min or steps > _near_max:
		return false
	for index in sim.tanks.size():
		if index != target and sim.tanks[index].alive:
			if _fields[index].distance(cell) <= steps:
				return false
	return true


## Uygun hücreleri sayar; `choose` >= 0 ise o sıradakine kutu koyar.
func _count_free(sim: Simulation, choose: int, target: int) -> int:
	var found := 0
	for gy in sim.walls.height:
		for gx in sim.walls.width:
			if not _is_free(sim, gx + 0.5, gy + 0.5):
				continue
			if target >= 0 and not _near_target(sim, Vector2i(gx, gy), target):
				continue
			if found == choose:
				place(gx + 0.5, gy + 0.5)
				sim.events.push(EventQueue.Type.PICKUP_SPAWN, gx + 0.5, gy + 0.5, -1, -1)
				return found + 1
			found += 1
	return found


func _is_free(sim: Simulation, at_x: float, at_y: float) -> bool:
	for tank in sim.tanks:
		var dx := tank.x - at_x
		var dy := tank.y - at_y
		if tank.alive and dx * dx + dy * dy < _min_tank * _min_tank:
			return false
	for i in count:
		var dx := x[i] - at_x
		var dy := y[i] - at_y
		if dx * dx + dy * dy < _min_pickup * _min_pickup:
			return false
	return true
