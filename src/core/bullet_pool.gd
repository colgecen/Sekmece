class_name BulletPool
extends RefCounted
## Mermiler (struct-of-arrays) ve süpürmeli sekme çözücüsü (PHYSICS §4).
##
## Canlı mermiler 0 .. count-1 aralığındadır; silinen merminin yerine sonuncusu taşınır.
## Süpürme döngüsü dizilerin sahibi olan bu sınıftadır: başka sınıfın Packed dizisine yazmak
## GDScript'te kopyalamaya yol açabilir.

## Bir tick'te mermi başına en çok sekme; aşılırsa mermi o tick durur ve `diag` artar.
const MAX_BOUNCES_PER_TICK: int = 8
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

## cast_walls sonucu.
var hit_t: float = 0.0
var hit_nx: float = 0.0
var hit_ny: float = 0.0
var hit_wall: int = -1

var _geom: Geom = Geom.new()
var _next_id: int = 0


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
	return i


func remove(i: int) -> void:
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
	count = last


## Tüm mermileri bir sabit adım ilerletir.
func step(walls: MazeWalls, dt: float, events: EventQueue) -> void:
	# Sondan başa: silinen yere taşınan mermi zaten işlenmiştir.
	var i := count - 1
	while i >= 0:
		age[i] += 1
		if age[i] > lifetime_ticks:
			remove(i)
		else:
			_advance(i, walls, dt, events)
		i -= 1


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


func _advance(i: int, walls: MazeWalls, dt: float, events: EventQueue) -> void:
	var px := x[i]
	var py := y[i]
	var speed_x := vx[i]
	var speed_y := vy[i]
	prev_x[i] = px
	prev_y[i] = py
	var time_left := dt
	var bounces := 0
	while true:
		var dx := speed_x * time_left
		var dy := speed_y * time_left
		if not cast_walls(walls, px, py, dx, dy):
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
		events.push(EventQueue.Type.BOUNCE, px, py, hit_wall, owner[i])
		time_left *= 1.0 - hit_t
		if time_left < MIN_TIME:
			break
	x[i] = px
	y[i] = py
	vx[i] = speed_x
	vy[i] = speed_y
