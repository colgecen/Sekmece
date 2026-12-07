class_name ShotFinder
extends RefCounted
## "Bu açıyla ateş edersem ne olur?" (BOTS §2.3, §2.6). Mermi yolu BulletTracer ile izlenir,
## tanklar bu iş için daire sayılır.

## Hedefi vurdu saymak için yolun merkeze en çok uzaklığı (gövde yarı genişliği + mermi, az dar).
const HIT_RADIUS: float = 0.17
## Kendine bu kadar yaklaşan yol tehlikelidir (gövdenin köşesi + mermi).
const SELF_RADIUS: float = 0.29
## Hedefin hızıyla ileri tahmin en çok bu kadar (sn): sonrası falcılık olur.
const MAX_LEAD_TIME: float = 0.6
const MAX_LEGS: int = 200

var tracer: BulletTracer
## Son başarılı reaches() için merminin hedefe varış süresi (sn).
var hit_time: float = 0.0

var _grace: float = 0.0
var _laser: BulletTracer
var _laser_parts: int = 0


func _init(config: Config, walls: MazeWalls) -> void:
	tracer = BulletTracer.new(config, walls)
	_grace = config.get_float("bullet.self_hit_grace")
	_laser = BulletTracer.new(config, walls)
	_laser.radius = config.get_float("weapons.laser.radius")
	_laser_parts = config.get_int("weapons.laser.beam_parts")


## Karenin (ax, ay)-(bx, by) doğru parçasına uzaklığı.
static func distance_squared(
	px: float, py: float, ax: float, ay: float, bx: float, by: float
) -> float:
	var dx := bx - ax
	var dy := by - ay
	var length := dx * dx + dy * dy
	var t := 0.0
	if length > 0.0:
		t = clampf(((px - ax) * dx + (py - ay) * dy) / length, 0.0, 1.0)
	var ox := ax + dx * t - px
	var oy := ay + dy * t - py
	return ox * ox + oy * oy


## `angle` ile atılan mermi, en çok `max_bounces` sekmeyle ve kendine uğramadan hedefi bulur mu.
func reaches(
	shooter: TankState,
	target: TankState,
	angle: float,
	max_bounces: int,
	flight: float,
	lead: float
) -> bool:
	tracer.from_muzzle(shooter.x, shooter.y, angle)
	var time := 0.0
	for i in MAX_LEGS:
		if tracer.bounces > max_bounces or time >= flight:
			return false
		var from_x := tracer.x
		var from_y := tracer.y
		var used := tracer.leg(flight - time)
		var ahead := minf(time + used * 0.5, MAX_LEAD_TIME) * lead
		var aim_x := target.x + target.vx * ahead
		var aim_y := target.y + target.vy * ahead
		var near := distance_squared(aim_x, aim_y, from_x, from_y, tracer.x, tracer.y)
		if near < HIT_RADIUS * HIT_RADIUS:
			hit_time = time + used * 0.5
			return true
		if _touches_shooter(shooter, from_x, from_y, time, used):
			return false
		time += used
	return false


## `angle` yönündeki lazer ışını hedefi bulur ve atana hiç uğramaz mı. Işın hedefte durmaz:
## bütün parçalar izlenir.
func laser_reaches(shooter: TankState, target: TankState, angle: float) -> bool:
	# Işın tankın merkezinden çıkar; hız 1 olduğundan süre = yol uzunluğu.
	_laser.start(shooter.x, shooter.y, cos(angle), sin(angle))
	var found := false
	var legs := 0
	while _laser.bounces < _laser_parts and legs < MAX_LEGS:
		legs += 1
		var from_x := _laser.x
		var from_y := _laser.y
		var first := _laser.bounces == 0
		_laser.leg(BulletTracer.SEGMENT)
		var near := distance_squared(target.x, target.y, from_x, from_y, _laser.x, _laser.y)
		found = found or near < HIT_RADIUS * HIT_RADIUS
		if first:
			continue
		near = distance_squared(shooter.x, shooter.y, from_x, from_y, _laser.x, _laser.y)
		if near < SELF_RADIUS * SELF_RADIUS:
			return false
	return found


## Mermi `window` saniye içinde atana geri dönmüyorsa true.
func is_safe(shooter: TankState, angle: float, window: float) -> bool:
	tracer.from_muzzle(shooter.x, shooter.y, angle)
	var time := 0.0
	for i in MAX_LEGS:
		if time >= window:
			break
		var from_x := tracer.x
		var from_y := tracer.y
		var used := tracer.leg(window - time)
		if _touches_shooter(shooter, from_x, from_y, time, used):
			return false
		time += used
	return true


## Parçanın dokunulmazlık süresinden sonraki kısmı atana değiyor mu.
func _touches_shooter(
	shooter: TankState, from_x: float, from_y: float, time: float, used: float
) -> bool:
	if time + used <= _grace or used <= 0.0:
		return false
	var skip := clampf((_grace - time) / used, 0.0, 1.0)
	return (
		distance_squared(
			shooter.x,
			shooter.y,
			lerpf(from_x, tracer.x, skip),
			lerpf(from_y, tracer.y, skip),
			tracer.x,
			tracer.y
		)
		< SELF_RADIUS * SELF_RADIUS
	)
