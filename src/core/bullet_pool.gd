class_name BulletPool
extends RefCounted
## Mermiler (struct-of-arrays), süpürmeli sekme ve tank isabeti çözücüsü (PHYSICS §4, §7).
##
## Canlı mermiler 0 .. count-1 aralığındadır; silinen merminin yerine sonuncusu taşınır.
## Süpürme döngüsü dizilerin sahibi olan bu sınıftadır: başka sınıfın Packed dizisine yazmak
## GDScript'te kopyalamaya yol açabilir.

## Bir tick'te mermi başına en çok sekme; aşılırsa mermi o tick durur ve `diag` artar.
const MAX_BOUNCES_PER_TICK: int = 8
## Sahip (tank) indeksi 0 .. MAX_OWNERS-1.
const MAX_OWNERS: int = 32
## Temas sonrası yüzeyden itme payı (hücre).
const SKIN: float = 1e-6
## Bundan kısa kalan süre yok sayılır (sonsuz döngü koruması).
const MIN_TIME: float = 1e-9

var capacity: int = 0
var count: int = 0
var radius: float = 0.0
var lifetime_ticks: int = 0
## Sekme sınırına takılan tick sayısı; testlerde 0 olmalı.
var diag: int = 0

var x: PackedFloat64Array = PackedFloat64Array()
var y: PackedFloat64Array = PackedFloat64Array()
var vx: PackedFloat64Array = PackedFloat64Array()
var vy: PackedFloat64Array = PackedFloat64Array()
## Tick başı konumu: çizimde ara değerleme için.
var prev_x: PackedFloat64Array = PackedFloat64Array()
var prev_y: PackedFloat64Array = PackedFloat64Array()
## Doğumdan beri geçen tick sayısı.
var age: PackedInt32Array = PackedInt32Array()
var owner: PackedInt32Array = PackedInt32Array()
## Mermiye ömrü boyunca sabit kimlik (yer değiştirse de aynı kalır).
var id: PackedInt32Array = PackedInt32Array()

## cast_walls / cast_shields sonucu.
var hit_t: float = 0.0
var hit_nx: float = 0.0
var hit_ny: float = 0.0
var hit_wall: int = -1

var _geom: Geom = Geom.new()
# Mermi başına yarıçap ve ömür; parçalar (frag, makineli) normal mermiden farklıdır.
var _radius_of: PackedFloat64Array = PackedFloat64Array()
var _life: PackedInt32Array = PackedInt32Array()
# 5 mermi sınırına sayılır mı.
var _counted: PackedByteArray = PackedByteArray()
var _next_id: int = 0
var _owned: PackedInt32Array = PackedInt32Array()

# İsabet kuralları (set_hit_rules).
var _hull_half_length: float = 0.0
var _hull_half_width: float = 0.0
var _grace_ticks: int = 0
var _shield_radius: float = 0.0
# Tick başında canlı tanklardan doldurulan hedef tablosu (nesne erişiminden ucuz).
var _targets: int = 0
var _t_index: PackedInt32Array = PackedInt32Array()
var _t_shield: PackedByteArray = PackedByteArray()
var _t_x: PackedFloat64Array = PackedFloat64Array()
var _t_y: PackedFloat64Array = PackedFloat64Array()
var _t_move_x: PackedFloat64Array = PackedFloat64Array()
var _t_move_y: PackedFloat64Array = PackedFloat64Array()
var _t_cos: PackedFloat64Array = PackedFloat64Array()
var _t_sin: PackedFloat64Array = PackedFloat64Array()
var _t_min_x: PackedFloat64Array = PackedFloat64Array()
var _t_min_y: PackedFloat64Array = PackedFloat64Array()
var _t_max_x: PackedFloat64Array = PackedFloat64Array()
var _t_max_y: PackedFloat64Array = PackedFloat64Array()
# cast_tanks sonucu.
var _tank_t: float = 0.0
# Mermi bu tick'te kalkandan yansıdı mı. Halka duvara taşarsa mermi ikisi arasında aynı noktada
# gidip gelirdi: tick başına tek yansıma bunu keser.
var _deflected: bool = false
# _sweep_shield sonucu.
var _circle_t: float = 0.0
var _circle_nx: float = 0.0
var _circle_ny: float = 0.0


func _init(max_bullets: int, bullet_radius: float, lifetime_in_ticks: int) -> void:
	capacity = max_bullets
	radius = bullet_radius
	lifetime_ticks = lifetime_in_ticks
	x.resize(capacity)
	y.resize(capacity)
	vx.resize(capacity)
	vy.resize(capacity)
	prev_x.resize(capacity)
	prev_y.resize(capacity)
	age.resize(capacity)
	owner.resize(capacity)
	id.resize(capacity)
	_radius_of.resize(capacity)
	_life.resize(capacity)
	_counted.resize(capacity)
	_owned.resize(MAX_OWNERS)


## Kalkan halkasının yarıçapı.
func set_shield_radius(shield_radius: float) -> void:
	_shield_radius = shield_radius


## Tank gövdesi yarı boyları ve merminin sahibine çarpmadığı tick sayısı.
func set_hit_rules(half_length: float, half_width: float, grace_ticks: int) -> void:
	_hull_half_length = half_length
	_hull_half_width = half_width
	_grace_ticks = grace_ticks


## Yeni mermi ekler ve yerini döner; havuz doluysa -1.
func spawn(at_x: float, at_y: float, velocity_x: float, velocity_y: float, owner_index: int) -> int:
	if count >= capacity:
		return -1
	var i := count
	x[i] = at_x
	y[i] = at_y
	prev_x[i] = at_x
	prev_y[i] = at_y
	vx[i] = velocity_x
	vy[i] = velocity_y
	age[i] = 0
	owner[i] = owner_index
	id[i] = _next_id
	_next_id += 1
	count += 1
	_radius_of[i] = radius
	_life[i] = lifetime_ticks
	_counted[i] = 1
	_owned[owner_index] += 1
	return i


## Silah parçası: kendi yarıçapı ve ömrü vardır, 5 mermi sınırına sayılmaz.
func spawn_fragment(
	at_x: float,
	at_y: float,
	velocity_x: float,
	velocity_y: float,
	owner_index: int,
	fragment_radius: float,
	fragment_life: int
) -> int:
	var i := spawn(at_x, at_y, velocity_x, velocity_y, owner_index)
	if i >= 0:
		_radius_of[i] = fragment_radius
		_life[i] = fragment_life
		_counted[i] = 0
		_owned[owner_index] -= 1
	return i


func radius_of(i: int) -> float:
	return _radius_of[i]


## Ömrü (tick) ve 5 mermi sınırına sayılıp sayılmadığı: durum özeti için.
func life_of(i: int) -> int:
	return _life[i]


func counted(i: int) -> bool:
	return _counted[i] != 0


func remove(i: int) -> void:
	_owned[owner[i]] -= _counted[i]
	var last := count - 1
	if i != last:
		x[i] = x[last]
		y[i] = y[last]
		vx[i] = vx[last]
		vy[i] = vy[last]
		prev_x[i] = prev_x[last]
		prev_y[i] = prev_y[last]
		age[i] = age[last]
		owner[i] = owner[last]
		id[i] = id[last]
		_radius_of[i] = _radius_of[last]
		_life[i] = _life[last]
		_counted[i] = _counted[last]
	count = last


## Bu tankın havada kaç mermisi var.
func owned_by(owner_index: int) -> int:
	return _owned[owner_index]


## Duran tanklara karşı anlık süpürme (namlu doğuşu): `limit` kesrinden önce vurulan,
## `shooter` olmayan ilk canlı tankın indeksini döner; yoksa -1.
func cast_resting_tanks(
	tanks: Array[TankState], shooter: int, px: float, py: float, dx: float, dy: float, limit: float
) -> int:
	var best := -1
	var best_t := limit
	for index in tanks.size():
		var tank := tanks[index]
		if index == shooter or not tank.alive or tank.shield_ticks > 0 or tank.immortal:
			continue
		var cos_a := cos(tank.angle)
		var sin_a := sin(tank.angle)
		var local_x := (px - tank.x) * cos_a + (py - tank.y) * sin_a
		var local_y := (py - tank.y) * cos_a - (px - tank.x) * sin_a
		var out_x := maxf(absf(local_x) - _hull_half_length, 0.0)
		var out_y := maxf(absf(local_y) - _hull_half_width, 0.0)
		var t := 0.0
		if out_x * out_x + out_y * out_y >= radius * radius:
			if not _geom.sweep_circle_aabb(
				local_x,
				local_y,
				dx * cos_a + dy * sin_a,
				dy * cos_a - dx * sin_a,
				radius,
				-_hull_half_length,
				-_hull_half_width,
				_hull_half_length,
				_hull_half_width
			):
				continue
			t = _geom.t
		if t <= best_t:
			best_t = t
			best = index
	return best


## Tüm mermileri bir sabit adım ilerletir. `tanks` bu tick'te çoktan hareket etmiş olmalı:
## tick başı pozu (prev_*) ile yeni konum arasındaki hareket de süpürülür. Vurulan ölür.
func step(walls: MazeWalls, dt: float, events: EventQueue, tanks: Array[TankState] = []) -> void:
	_load_targets(tanks)
	# Sondan başa: silinen yere taşınan mermi zaten işlenmiştir.
	var i := count - 1
	var normal_radius := radius
	while i >= 0:
		age[i] += 1
		if age[i] > _life[i]:
			remove(i)
		else:
			# Süpürme yardımcıları `radius` alanını okur: bu merminin yarıçapı geçerli olur.
			radius = _radius_of[i]
			_advance(i, walls, dt, events, tanks)
		i -= 1
	radius = normal_radius


## Mermi yarıçaplı daire (px, py) noktasından (dx, dy) giderken ilk çarpacağı duvarı bulur.
## Bulursa hit_t, hit_nx, hit_ny, hit_wall dolar.
func cast_walls(walls: MazeWalls, px: float, py: float, dx: float, dy: float) -> bool:
	var low_x := minf(px, px + dx) - radius
	var high_x := maxf(px, px + dx) + radius
	var low_y := minf(py, py + dy) - radius
	var high_y := maxf(py, py + dy) + radius
	var cell_x := floori(low_x)
	var cell_y := floori(low_y)
	# Hızlı yol: kutu tek bir hücrenin duvarsız iç bölgesinde.
	var half := walls.half_thickness
	if (
		low_x - cell_x > half
		and high_x - cell_x < 1.0 - half
		and low_y - cell_y > half
		and high_y - cell_y < 1.0 - half
	):
		return false

	var width := walls.width
	var first_x := clampi(cell_x, 0, width - 1)
	var last_x := clampi(floori(high_x), 0, width - 1)
	var first_y := clampi(cell_y, 0, walls.height - 1)
	var last_y := clampi(floori(high_y), 0, walls.height - 1)
	var starts := walls.cell_start
	var items := walls.cell_items
	var min_x := walls.min_x
	var min_y := walls.min_y
	var max_x := walls.max_x
	var max_y := walls.max_y

	var found := false
	hit_t = INF
	for gy in range(first_y, last_y + 1):
		for gx in range(first_x, last_x + 1):
			var cell := gy * width + gx
			for k in range(starts[cell], starts[cell + 1]):
				var w := items[k]
				if min_x[w] > high_x or max_x[w] < low_x or min_y[w] > high_y or max_y[w] < low_y:
					continue
				if (
					_geom.sweep_circle_aabb(
						px, py, dx, dy, radius, min_x[w], min_y[w], max_x[w], max_y[w]
					)
					and _geom.t < hit_t
				):
					found = true
					hit_t = _geom.t
					hit_nx = _geom.nx
					hit_ny = _geom.ny
					hit_wall = w
	return found


## Canlı tankların tick içi hareketini hedef tablosuna yazar.
func _load_targets(tanks: Array[TankState]) -> void:
	_targets = 0
	if tanks.is_empty():
		return
	if _t_index.size() < tanks.size():
		var size := tanks.size()
		_t_index.resize(size)
		_t_shield.resize(size)
		_t_x.resize(size)
		_t_y.resize(size)
		_t_move_x.resize(size)
		_t_move_y.resize(size)
		_t_cos.resize(size)
		_t_sin.resize(size)
		_t_min_x.resize(size)
		_t_min_y.resize(size)
		_t_max_x.resize(size)
		_t_max_y.resize(size)
	var hull_reach := sqrt(
		_hull_half_length * _hull_half_length + _hull_half_width * _hull_half_width
	)
	for index in tanks.size():
		var tank := tanks[index]
		# Ölümsüz tank hedef değildir (kalkanı varsa halka yine yansıtır).
		if not tank.alive or (tank.immortal and tank.shield_ticks <= 0):
			continue
		var k := _targets
		var shielded := tank.shield_ticks > 0
		var reach := maxf(hull_reach, _shield_radius) if shielded else hull_reach
		_t_index[k] = index
		_t_shield[k] = 1 if shielded else 0
		_t_x[k] = tank.prev_x
		_t_y[k] = tank.prev_y
		_t_move_x[k] = tank.x - tank.prev_x
		_t_move_y[k] = tank.y - tank.prev_y
		_t_cos[k] = cos(tank.prev_angle)
		_t_sin[k] = sin(tank.prev_angle)
		_t_min_x[k] = minf(tank.x, tank.prev_x) - reach
		_t_min_y[k] = minf(tank.y, tank.prev_y) - reach
		_t_max_x[k] = maxf(tank.x, tank.prev_x) + reach
		_t_max_y[k] = maxf(tank.y, tank.prev_y) + reach
		_targets += 1


## Merminin yolunda `limit` kesrinden önce vurulan ilk hedefi bulur; yoksa -1.
## Hesap tankın yerel çerçevesinde bağıl hareketle yapılır: hareketli tank kaçırılmaz.
## `elapsed` ve `span`: bu parçanın tick içindeki başlangıcı ve süresi (0..1).
func _cast_tanks(
	i: int, px: float, py: float, dx: float, dy: float, elapsed: float, span: float, limit: float
) -> int:
	var low_x := minf(px, px + dx) - radius
	var high_x := maxf(px, px + dx) + radius
	var low_y := minf(py, py + dy) - radius
	var high_y := maxf(py, py + dy) + radius
	var protected := owner[i] if age[i] <= _grace_ticks else -1
	var best := -1
	var best_t := limit
	for k in _targets:
		if (
			low_x > _t_max_x[k]
			or high_x < _t_min_x[k]
			or low_y > _t_max_y[k]
			or high_y < _t_min_y[k]
		):
			continue
		var index := _t_index[k]
		if index < 0 or index == protected or (_deflected and _t_shield[k] != 0):
			continue
		var rel_x := px - (_t_x[k] + _t_move_x[k] * elapsed)
		var rel_y := py - (_t_y[k] + _t_move_y[k] * elapsed)
		var cos_a := _t_cos[k]
		var sin_a := _t_sin[k]
		var local_x := rel_x * cos_a + rel_y * sin_a
		var local_y := rel_y * cos_a - rel_x * sin_a
		var out_x := maxf(absf(local_x) - _hull_half_length, 0.0)
		var out_y := maxf(absf(local_y) - _hull_half_width, 0.0)
		var t := 0.0
		if _t_shield[k] != 0:
			var move_x := dx - _t_move_x[k] * span
			var move_y := dy - _t_move_y[k] * span
			if not _sweep_shield(rel_x, rel_y, move_x, move_y, dx, dy, radius):
				continue
			t = _circle_t
		# Zaten temastaysa yön ne olursa olsun isabet (süpürme uzaklaşanı saymaz).
		elif out_x * out_x + out_y * out_y >= radius * radius:
			var move_x := dx - _t_move_x[k] * span
			var move_y := dy - _t_move_y[k] * span
			if not _geom.sweep_circle_aabb(
				local_x,
				local_y,
				move_x * cos_a + move_y * sin_a,
				move_y * cos_a - move_x * sin_a,
				radius,
				-_hull_half_length,
				-_hull_half_width,
				_hull_half_length,
				_hull_half_width
			):
				continue
			t = _geom.t
		if t <= best_t:
			best_t = t
			best = k
	if best >= 0:
		_tank_t = best_t
	return best


## Halkaya (merkez göreli) süpürme. Yalnız dünyada halkaya doğru giden mermi sayılır: yansıyan
## mermi bir daha yakalanmaz. Konum itilmez (duvar dibindeki halka mermiyi duvara sokmasın).
func _sweep_shield(
	rel_x: float,
	rel_y: float,
	move_x: float,
	move_y: float,
	world_x: float,
	world_y: float,
	bullet: float
) -> bool:
	var reach := _shield_radius + bullet
	var c := rel_x * rel_x + rel_y * rel_y - reach * reach
	var t := 0.0
	if c > 0.0:
		var a := move_x * move_x + move_y * move_y
		var half_b := rel_x * move_x + rel_y * move_y
		var disc := half_b * half_b - a * c
		if half_b >= 0.0 or disc < 0.0:
			return false
		t = (-half_b - sqrt(disc)) / a
		if t > 1.0:
			return false
		t = maxf(t, 0.0)
	var out_x := rel_x + move_x * t
	var out_y := rel_y + move_y * t
	var length := sqrt(out_x * out_x + out_y * out_y)
	if length == 0.0 or world_x * out_x + world_y * out_y >= 0.0:
		return false
	_circle_t = t
	_circle_nx = out_x / length
	_circle_ny = out_y / length
	return true


## Mermi / füze / ışın parçasının `limit`'ten önce çarptığı kalkan; bulursa hit_t, hit_nx, hit_ny
## dolar ve tankın indeksi döner (yoksa -1). `skip`: ışının ilk parçasında sahibi.
func cast_shields(
	tanks: Array[TankState], px: float, py: float, dx: float, dy: float, limit: float, skip: int
) -> int:
	var best := -1
	var best_t := limit
	for index in tanks.size():
		var tank := tanks[index]
		if index == skip or not tank.alive or tank.shield_ticks <= 0:
			continue
		if _sweep_shield(px - tank.x, py - tank.y, dx, dy, dx, dy, radius) and _circle_t <= best_t:
			best = index
			best_t = _circle_t
			hit_t = _circle_t
			hit_nx = _circle_nx
			hit_ny = _circle_ny
	return best


func _advance(
	i: int, walls: MazeWalls, dt: float, events: EventQueue, tanks: Array[TankState]
) -> void:
	var px := x[i]
	var py := y[i]
	var speed_x := vx[i]
	var speed_y := vy[i]
	prev_x[i] = px
	prev_y[i] = py
	var time_left := dt
	var bounces := 0
	_deflected = false
	while true:
		var dx := speed_x * time_left
		var dy := speed_y * time_left
		var wall := cast_walls(walls, px, py, dx, dy)
		if _targets > 0:
			# Duvar ile tanktan hangisi daha erkense o işlenir.
			var span := time_left / dt
			var limit := hit_t if wall else 1.0
			var k := _cast_tanks(i, px, py, dx, dy, 1.0 - span, span, limit)
			if k >= 0 and _t_shield[k] != 0:
				# Kalkandan yansı; konum yol üzerinde kalır.
				var target := _t_index[k]
				var at_x := px + dx * _tank_t
				var at_y := py + dy * _tank_t
				var done := 1.0 - span + span * _tank_t
				var nx := at_x - (_t_x[k] + _t_move_x[k] * done)
				var ny := at_y - (_t_y[k] + _t_move_y[k] * done)
				var length := sqrt(nx * nx + ny * ny)
				if length > 0.0 and bounces < MAX_BOUNCES_PER_TICK:
					bounces += 1
					_deflected = true
					nx /= length
					ny /= length
					px = at_x
					py = at_y
					var into := speed_x * nx + speed_y * ny
					if into < 0.0:
						speed_x -= 2.0 * into * nx
						speed_y -= 2.0 * into * ny
					events.push(EventQueue.Type.BOUNCE, px, py, -1, owner[i], id[i])
					time_left *= 1.0 - _tank_t
					if time_left < MIN_TIME:
						break
					continue
				diag += 1
				break
			if k >= 0:
				var victim := _t_index[k]
				_t_index[k] = -1
				tanks[victim].alive = false
				events.push(
					EventQueue.Type.DEATH, px + dx * _tank_t, py + dy * _tank_t, victim, owner[i]
				)
				remove(i)
				return
		if not wall:
			px += dx
			py += dy
			break
		if bounces == MAX_BOUNCES_PER_TICK:
			diag += 1
			break
		bounces += 1
		px += dx * hit_t + hit_nx * SKIN
		py += dy * hit_t + hit_ny * SKIN
		# Yansıma: v' = v - 2 (v . n) n. Büyüklük korunur.
		var along := speed_x * hit_nx + speed_y * hit_ny
		speed_x -= 2.0 * along * hit_nx
		speed_y -= 2.0 * along * hit_ny
		events.push(EventQueue.Type.BOUNCE, px, py, hit_wall, owner[i], id[i])
		time_left *= 1.0 - hit_t
		if time_left < MIN_TIME:
			break
	x[i] = px
	y[i] = py
	vx[i] = speed_x
	vy[i] = speed_y
