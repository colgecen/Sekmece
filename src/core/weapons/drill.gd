class_name Drill
extends RefCounted
## Matkap (WEAPONS §2.7): namlu ucundaki kısa çubuk duvarları yok sayar. Dönerken süpürdüğü
## yayda ilk değdiği rakibi öldürür ve biter. Tick içinde bellek ayırmaz.

## Anında dönüşte atlanmasın diye yay bu açıdan büyük adımlarla taranmaz.
const MAX_STEP: float = PI / 36.0

var duration_ticks: int = 0
## Çubuğun tank merkezinden başladığı uzaklık ve boyu (hücre).
var start: float = 0.0
var length: float = 0.0
var radius: float = 0.0

var _geom: Geom = Geom.new()
var _half_length: float = 0.0
var _half_width: float = 0.0


func _init(config: Config) -> void:
	duration_ticks = roundi(
		config.get_float("weapons.drill.duration") * config.get_int("sim.tick_hz")
	)
	start = config.get_float("weapons.drill.start")
	length = config.get_float("weapons.drill.length")
	radius = config.get_float("weapons.drill.radius")
	_half_length = config.get_float("tank.hull_length") / 2.0
	_half_width = config.get_float("tank.hull_width") / 2.0


## `alive_before`: aynı tick'te vurulan tankın matkabı da işler (sıra avantajı olmasın).
func update(sim: Simulation, alive_before: PackedByteArray) -> void:
	for index in sim.tanks.size():
		var tank := sim.tanks[index]
		if tank.drill_ticks <= 0 or alive_before[index] == 0:
			continue
		var turned := angle_difference(tank.prev_turret_angle, tank.turret_angle)
		var steps := maxi(ceili(absf(turned) / MAX_STEP), 1)
		for step in range(1, steps + 1):
			var angle := tank.prev_turret_angle + turned * step / steps
			if _bite(sim, index, angle):
				tank.drill_ticks = 0
				break


## Bu açıdaki çubuk bir rakibi öldürdüyse true (kalkanlı ölmez, matkap sürer).
func _bite(sim: Simulation, index: int, angle: float) -> bool:
	var owner := sim.tanks[index]
	var dx := cos(angle)
	var dy := sin(angle)
	for victim in sim.tanks.size():
		var tank := sim.tanks[victim]
		if victim == index or not tank.alive:
			continue
		if not _crosses(tank, owner.x + dx * start, owner.y + dy * start, dx, dy):
			continue
		sim.kill(victim, index, tank.x, tank.y)
		if not tank.alive:
			return true
	return false


func _crosses(tank: TankState, px: float, py: float, dir_x: float, dir_y: float) -> bool:
	var c := cos(tank.angle)
	var s := sin(tank.angle)
	var rx := px - tank.x
	var ry := py - tank.y
	var local_x := rx * c + ry * s
	var local_y := ry * c - rx * s
	var out_x := maxf(absf(local_x) - _half_length, 0.0)
	var out_y := maxf(absf(local_y) - _half_width, 0.0)
	if out_x * out_x + out_y * out_y < radius * radius:
		return true
	var move_x := dir_x * length
	var move_y := dir_y * length
	return _geom.sweep_circle_aabb(
		local_x,
		local_y,
		move_x * c + move_y * s,
		move_y * c - move_x * s,
		radius,
		-_half_length,
		-_half_width,
		_half_length,
		_half_width
	)
