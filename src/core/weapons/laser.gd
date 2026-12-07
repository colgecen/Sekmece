class_name Laser
extends RefCounted
## Lazer (WEAPONS §2.1, PHYSICS §9): anlık ışın, en çok `parts` parça, yoldaki herkes vurulur.
## Aynı iz sürme hem nişan önizlemesi hem atış içindir.

## Işın bu uzunlukta adımlarla taranır: her adımda yalnız birkaç hücrenin duvarlarına bakılır.
const STEP: float = 1.0

var radius: float = 0.0
var parts: int = 0

var _beam_time: int = 0
var _reach: float = 0.0
var _geom: Geom = Geom.new()
# Tank başına son atışın noktaları (düz dizi, `_stride` aralıklı), sayısı ve ekranda kalacağı
# tick (görünüm için). Atış tick içinde olduğundan hepsi kurulumda ayrılır.
var _beams: PackedFloat64Array = PackedFloat64Array()
var _beam_size: PackedInt32Array = PackedInt32Array()
var _beam_left: PackedInt32Array = PackedInt32Array()
var _stride: int = 0
# Son iz sürmenin noktaları ve dolu eleman sayısı.
var _path: PackedFloat64Array = PackedFloat64Array()
var _path_size: int = 0
var _half_length: float = 0.0
var _half_width: float = 0.0


func _init(config: Config) -> void:
	radius = config.get_float("weapons.laser.radius")
	parts = config.get_int("weapons.laser.beam_parts")
	_beam_time = roundi(config.get_float("weapons.laser.beam_time") * config.get_int("sim.tick_hz"))
	var max_size := config.get_int_pair("grid.max_size")
	_reach = float(max_size.x + max_size.y)
	_half_length = config.get_float("tank.hull_length") / 2.0
	_half_width = config.get_float("tank.hull_width") / 2.0
	_stride = (parts + 1) * 2
	_path.resize(_stride)
	_beams.resize(_stride * BulletPool.MAX_OWNERS)
	_beam_size.resize(BulletPool.MAX_OWNERS)
	_beam_left.resize(BulletPool.MAX_OWNERS)


## Işının köşe noktaları [x0, y0, x1, y1, ...]; ilk nokta tankın merkezidir.
func trace(sim: Simulation, index: int) -> PackedFloat64Array:
	_trace(sim, index)
	return _path.slice(0, _path_size)


## trace() gibi, ama noktaları `_path`'e yazar ve bellek ayırmaz.
func _trace(sim: Simulation, index: int) -> void:
	var tank := sim.tanks[index]
	var px := tank.x
	var py := tank.y
	var dx := cos(tank.turret_angle)
	var dy := sin(tank.turret_angle)
	_path[0] = px
	_path[1] = py
	_path_size = 2
	var pool := sim.bullets
	var bullet_radius := pool.radius
	pool.radius = radius
	var travelled := 0.0
	var made := 0
	# Merkezden çıkar: duvara dayalıyken ışın duvarın ötesinden başlamaz.
	while made < parts and travelled < _reach * parts:
		var wall := pool.cast_walls(sim.walls, px, py, dx * STEP, dy * STEP)
		var limit := pool.hit_t if wall else 1.0
		# Kalkan duvardan önce geliyorsa ışın oradan yansır (sahibi ilk parçada hariç).
		var skip := index if made == 0 else -1
		var shield := pool.cast_shields(sim.tanks, px, py, dx * STEP, dy * STEP, limit, skip)
		if wall or shield >= 0:
			var skin := BulletPool.SKIN if shield < 0 else 0.0
			px += dx * STEP * pool.hit_t + pool.hit_nx * skin
			py += dy * STEP * pool.hit_t + pool.hit_ny * skin
			var along := dx * pool.hit_nx + dy * pool.hit_ny
			dx -= 2.0 * along * pool.hit_nx
			dy -= 2.0 * along * pool.hit_ny
			_path[_path_size] = px
			_path[_path_size + 1] = py
			_path_size += 2
			made += 1
		else:
			px += dx * STEP
			py += dy * STEP
			travelled += STEP
	pool.radius = bullet_radius


## Atış: ışın boyunca herkes ölür. Sahibi ilk parçada güvendedir (namludan çıkar).
func fire(sim: Simulation, index: int) -> void:
	_trace(sim, index)
	for k in _path_size:
		_beams[index * _stride + k] = _path[k]
	_beam_size[index] = _path_size
	_beam_left[index] = _beam_time
	sim.events.push(EventQueue.Type.LASER, _path[0], _path[1], index, -1)
	@warning_ignore("integer_division")
	var segments := _path_size / 2 - 1
	for segment in segments:
		var at := segment * 2
		for victim in sim.tanks.size():
			if victim == index and segment == 0:
				continue
			var tank := sim.tanks[victim]
			if tank.alive and _crosses(tank, at):
				sim.kill(victim, index, tank.x, tank.y)


## Son atışın noktaları (görünüm için).
func beam(index: int) -> PackedFloat64Array:
	return _beams.slice(index * _stride, index * _stride + _beam_size[index])


func beam_ticks(index: int) -> int:
	return _beam_left[index]


func update() -> void:
	for i in _beam_left.size():
		if _beam_left[i] > 0:
			_beam_left[i] -= 1


func _crosses(tank: TankState, at: int) -> bool:
	var c := cos(tank.angle)
	var s := sin(tank.angle)
	var rx := _path[at] - tank.x
	var ry := _path[at + 1] - tank.y
	var local_x := rx * c + ry * s
	var local_y := ry * c - rx * s
	var out_x := maxf(absf(local_x) - _half_length, 0.0)
	var out_y := maxf(absf(local_y) - _half_width, 0.0)
	if out_x * out_x + out_y * out_y < radius * radius:
		return true
	var dx := _path[at + 2] - _path[at]
	var dy := _path[at + 3] - _path[at + 1]
	return _geom.sweep_circle_aabb(
		local_x,
		local_y,
		dx * c + dy * s,
		dy * c - dx * s,
		radius,
		-_half_length,
		-_half_width,
		_half_length,
		_half_width
	)
