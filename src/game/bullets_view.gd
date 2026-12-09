class_name BulletsView
extends Node2D
## Mermiler, izleri ve sekme kıvılcımları (TANKS §3). Hücre biriminde çizilir.
## İz, sekme noktasını da içerdiği için duvarın içinden kestirme yapmaz.

const TRAIL_POINTS: int = 6
## İz noktası kaç tick'te bir alınır (kare hızından bağımsız).
const TRAIL_EVERY: int = 2
const TRAIL_ALPHA: float = 0.35
const SLOTS: int = 512
const SPARK_TIME: float = 2.0 / 60.0
const SPARKS: int = 32

var radius: float = 0.045
## Beyaz dolgu, sahibinin renginde halka, %25 büyük (erişilebilirlik).
var high_contrast: bool = false
var sparks_enabled: bool = true
## Tank renkleri; boşsa varsayılan palet.
var colors: Array[Color] = []

var _sim: Simulation
var _alpha: float = 0.0
var _trail_id: PackedInt32Array = PackedInt32Array()
var _trails: Array[PackedVector2Array] = []
var _spark_at: PackedVector2Array = PackedVector2Array()
var _spark_left: PackedFloat64Array = PackedFloat64Array()
var _next_spark: int = 0


func _init() -> void:
	_trail_id.resize(SLOTS)
	_trails.resize(SLOTS)
	_spark_at.resize(SPARKS)
	_spark_left.resize(SPARKS)
	clear()


func clear() -> void:
	_trail_id.fill(-1)
	for i in SLOTS:
		_trails[i] = PackedVector2Array()
	_spark_left.fill(0.0)
	_sim = null
	queue_redraw()


## Top zeminin mürekkep rengidir (koyu zeminde beyaz, açıkta siyah); sahibi halka ve iz belirtir.
func fill_color(_owner_index: int) -> Color:
	return Tokens.ink_for(Tokens.BG)


func ring_color(owner_index: int) -> Color:
	return owner_color(owner_index)


func owner_color(owner_index: int) -> Color:
	if owner_index < colors.size():
		return colors[owner_index]
	return TankPalette.default_for(owner_index)


## `base`: merminin gerçek yarıçapı (parçalar küçüktür); verilmezse normal mermi.
func drawn_radius(base: float = -1.0) -> float:
	var size := radius if base < 0.0 else base
	return size * (1.25 if high_contrast else 1.0)


## Merminin iz noktaları, eskiden yeniye.
func trail(bullet_id: int) -> PackedVector2Array:
	var slot := bullet_id % SLOTS
	return _trails[slot] if _trail_id[slot] == bullet_id else PackedVector2Array()


func spark(x: float, y: float) -> void:
	if not sparks_enabled:
		return
	_spark_at[_next_spark] = Vector2(x, y)
	_spark_left[_next_spark] = SPARK_TIME + 1e-6
	_next_spark = (_next_spark + 1) % SPARKS


func sparks_alive() -> int:
	var alive := 0
	for left in _spark_left:
		if left > 0.0:
			alive += 1
	return alive


## Her sim adımından sonra: sekme noktaları ve düzenli aralıklı konumlar ize eklenir.
func on_tick(sim: Simulation) -> void:
	var events := sim.events
	for e in events.count:
		if events.type[e] == EventQueue.Type.BOUNCE and events.c[e] >= 0:
			_add_point(events.c[e], Vector2(events.x[e], events.y[e]))
	var pool := sim.bullets
	var sample := sim.tick % TRAIL_EVERY == 0
	for i in pool.count:
		var id := pool.id[i]
		if _trail_id[id % SLOTS] != id:
			_add_point(id, Vector2(pool.prev_x[i], pool.prev_y[i]))
		if sample:
			_add_point(id, Vector2(pool.x[i], pool.y[i]))


func refresh(sim: Simulation, alpha: float, delta: float) -> void:
	_sim = sim
	_alpha = alpha
	for i in SPARKS:
		_spark_left[i] -= delta
	queue_redraw()


func _add_point(bullet_id: int, at: Vector2) -> void:
	var slot := bullet_id % SLOTS
	if _trail_id[slot] != bullet_id:
		_trail_id[slot] = bullet_id
		_trails[slot] = PackedVector2Array()
	var points := _trails[slot]
	points.append(at)
	if points.size() > TRAIL_POINTS:
		points.remove_at(0)
	_trails[slot] = points


func _draw() -> void:
	if _sim != null:
		var pool := _sim.bullets
		for i in pool.count:
			_draw_bullet(pool, i)
	for i in SPARKS:
		if _spark_left[i] > 0.0:
			for ray in 3:
				var direction := Vector2.from_angle(ray * TAU / 3.0 + i)
				draw_line(
					_spark_at[i] + direction * 0.02,
					_spark_at[i] + direction * 0.08,
					Tokens.ink_for(Tokens.BG),
					0.012,
					true
				)


## Çizilecek iz: kayıtlı noktalar ve merminin ara değerlenmiş konumu.
func drawn_trail(i: int) -> PackedVector2Array:
	var pool := _sim.bullets
	var points := trail(pool.id[i]).duplicate()
	var at := Interp.position(pool.prev_x[i], pool.prev_y[i], pool.x[i], pool.y[i], _alpha)
	# Örnekleme tick'inde son nokta şimdiki konumdur ve çizim bir adım geride olduğundan
	# yerini `at` alır; diğer tick'lerde son nokta (belki sekme noktası) korunur.
	if not points.is_empty() and _sim.tick % TRAIL_EVERY == 0:
		points[points.size() - 1] = at
	else:
		points.append(at)
	return points


func _draw_bullet(pool: BulletPool, i: int) -> void:
	var at := Interp.position(pool.prev_x[i], pool.prev_y[i], pool.x[i], pool.y[i], _alpha)
	var tint := owner_color(pool.owner[i])
	var points := drawn_trail(i)
	var size := points.size()
	for k in size - 1:
		var fade := TRAIL_ALPHA * (k + 1) / size
		draw_line(points[k], points[k + 1], Color(tint, fade), radius, true)
	var r := drawn_radius(pool.radius_of(i))
	# Küçük dairede kenar yumuşatmalı dolgu sönük kalır (ölçüldü): dolgu düz, yumuşatmayı halka yapar.
	draw_circle(at, r, fill_color(pool.owner[i]))
	draw_arc(
		at, r, 0.0, TAU, 20, ring_color(pool.owner[i]), 0.016 if high_contrast else 0.012, true
	)
