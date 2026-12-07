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
# Tank başına son atışın noktaları ve ekranda kalacağı tick (görünüm için).
var _beams: Array[PackedFloat64Array] = []
var _beam_left: PackedInt32Array = PackedInt32Array()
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


## Işının köşe noktaları [x0, y0, x1, y1, ...]; ilk nokta tankın merkezidir.
func trace(sim: Simulation, index: int) -> PackedFloat64Array:
	var tank := sim.tanks[index]
	var px := tank.x
	var py := tank.y
	var dx := cos(tank.turret_angle)
	var dy := sin(tank.turret_angle)
	var points := PackedFloat64Array([px, py])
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
			points.append(px)
			points.append(py)
			made += 1
		else:
			px += dx * STEP
			py += dy * STEP
			travelled += STEP
	pool.radius = bullet_radius
	return points


## Atış: ışın boyunca herkes ölür. Sahibi ilk parçada güvendedir (namludan çıkar).
func fire(sim: Simulation, index: int) -> void:
	var points := trace(sim, index)
	while _beams.size() <= index:
		_beams.append(PackedFloat64Array())
		_beam_left.append(0)
	_beams[index] = points
	_beam_left[index] = _beam_time
	sim.events.push(EventQueue.Type.LASER, points[0], points[1], index, -1)
	@warning_ignore("integer_division")
	var segments := points.size() / 2 - 1
	for segment in segments:
		var at := segment * 2
		for victim in sim.tanks.size():
			if victim == index and segment == 0:
				continue
			var tank := sim.tanks[victim]
			if tank.alive and _crosses(tank, points, at):
				sim.kill(victim, index, tank.x, tank.y)


func beam(index: int) -> PackedFloat64Array:
	return _beams[index] if index < _beams.size() else PackedFloat64Array()


func beam_ticks(index: int) -> int:
	return _beam_left[index] if index < _beam_left.size() else 0


func update() -> void:
	for i in _beam_left.size():
		if _beam_left[i] > 0:
			_beam_left[i] -= 1


func _crosses(tank: TankState, points: PackedFloat64Array, at: int) -> bool:
	var c := cos(tank.angle)
	var s := sin(tank.angle)
	var rx := points[at] - tank.x
	var ry := points[at + 1] - tank.y
	var local_x := rx * c + ry * s
	var local_y := ry * c - rx * s
	var out_x := maxf(absf(local_x) - _half_length, 0.0)
	var out_y := maxf(absf(local_y) - _half_width, 0.0)
	if out_x * out_x + out_y * out_y < radius * radius:
		return true
	var dx := points[at + 2] - points[at]
	var dy := points[at + 3] - points[at + 1]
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
