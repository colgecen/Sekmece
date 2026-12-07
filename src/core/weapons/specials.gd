class_name Specials
extends RefCounted
## Tek tek yönetilen özel mermiler (WEAPONS §2): frag bombası (ve füzeler).
## Sabit sayıda yuva; tick içinde bellek ayrılmaz. Tank başına aynı anda en çok 2 nesne.

enum Type { BOMB, HOMING, REMOTE }

const CAPACITY: int = 16
const PER_TANK: int = 2

var active: PackedByteArray = PackedByteArray()
var type: PackedInt32Array = PackedInt32Array()
var owner: PackedInt32Array = PackedInt32Array()
## Yuva yeniden kullanılsa da değişen sıra numarası (tank.remote bunu tutar).
var serial: PackedInt32Array = PackedInt32Array()
var age: PackedInt32Array = PackedInt32Array()
var x: PackedFloat64Array = PackedFloat64Array()
var y: PackedFloat64Array = PackedFloat64Array()
var prev_x: PackedFloat64Array = PackedFloat64Array()
var prev_y: PackedFloat64Array = PackedFloat64Array()
var vx: PackedFloat64Array = PackedFloat64Array()
var vy: PackedFloat64Array = PackedFloat64Array()

var bomb_radius: float = 0.0

var _next_serial: int = 0
var _grace: int = 0
var _bomb_speed: float = 0.0
var _fuse: int = 0
var _shards: int = 0
var _shard_speed: float = 0.0
var _shard_life: int = 0
var _shard_radius: float = 0.0
var _shard_jitter: float = 0.0


func _init(config: Config) -> void:
	var hz := config.get_int("sim.tick_hz")
	_grace = roundi(config.get_float("bullet.self_hit_grace") * hz)
	_bomb_speed = (
		config.get_float("bullet.speed") * config.get_float("weapons.frag.bomb_speed_scale")
	)
	bomb_radius = config.get_float("weapons.frag.bomb_radius")
	_fuse = roundi(config.get_float("weapons.frag.fuse_max") * hz)
	_shards = config.get_int("weapons.frag.shards")
	_shard_speed = config.get_float("weapons.frag.shard_speed")
	_shard_life = roundi(config.get_float("weapons.frag.shard_life") * hz)
	_shard_radius = config.get_float("weapons.frag.shard_radius")
	_shard_jitter = deg_to_rad(config.get_float("weapons.frag.shard_jitter_deg"))
	active.resize(CAPACITY)
	type.resize(CAPACITY)
	owner.resize(CAPACITY)
	serial.resize(CAPACITY)
	age.resize(CAPACITY)
	x.resize(CAPACITY)
	y.resize(CAPACITY)
	prev_x.resize(CAPACITY)
	prev_y.resize(CAPACITY)
	vx.resize(CAPACITY)
	vy.resize(CAPACITY)


func count_of(tank: int) -> int:
	var found := 0
	for i in CAPACITY:
		if active[i] != 0 and owner[i] == tank:
			found += 1
	return found


## Tankın ilk canlı nesnesinin yuvası; yoksa -1.
func first_of(tank: int) -> int:
	for i in CAPACITY:
		if active[i] != 0 and owner[i] == tank:
			return i
	return -1


## Sıra numarası verilen nesnenin yuvası; artık yoksa -1.
func slot_of(number: int) -> int:
	for i in CAPACITY:
		if active[i] != 0 and serial[i] == number:
			return i
	return -1


## Namludan bomba atar. Atılamazsa (tankın 2 nesnesi var ya da yuva yok) false.
func launch_bomb(sim: Simulation, tank_index: int) -> bool:
	var slot := _free_slot(tank_index)
	if slot < 0:
		return false
	var tank := sim.tanks[tank_index]
	var dir_x := cos(tank.turret_angle)
	var dir_y := sin(tank.turret_angle)
	var reach := sim.gun.muzzle_offset
	var pool := sim.bullets
	var normal_radius := pool.radius
	pool.radius = bomb_radius
	var wall := pool.cast_walls(sim.walls, tank.x, tank.y, dir_x * reach, dir_y * reach)
	var travel := reach * (pool.hit_t if wall else 1.0)
	pool.radius = normal_radius
	_start(slot, Type.BOMB, tank_index, tank.x + dir_x * travel, tank.y + dir_y * travel)
	vx[slot] = dir_x * _bomb_speed
	vy[slot] = dir_y * _bomb_speed
	tank.remote = serial[slot]
	sim.events.push(EventQueue.Type.FIRE, x[slot], y[slot], tank_index, -1)
	# Duvara dayalıyken atılan bomba ilk duvar temasında, yani hemen patlar.
	if wall:
		detonate(sim, slot)
	return true


func detonate(sim: Simulation, slot: int) -> void:
	sim.events.push(EventQueue.Type.EXPLOSION, x[slot], y[slot], owner[slot], type[slot])
	for k in _shards:
		var angle := TAU * k / _shards + (sim.rng.next_float() * 2.0 - 1.0) * _shard_jitter
		sim.bullets.spawn_fragment(
			x[slot],
			y[slot],
			cos(angle) * _shard_speed,
			sin(angle) * _shard_speed,
			owner[slot],
			_shard_radius,
			_shard_life
		)
	_remove(sim, slot)


func update(sim: Simulation) -> void:
	for i in CAPACITY:
		if active[i] != 0:
			_update_bomb(sim, i)


func _update_bomb(sim: Simulation, i: int) -> void:
	age[i] += 1
	prev_x[i] = x[i]
	prev_y[i] = y[i]
	var dx := vx[i] * sim.dt
	var dy := vy[i] * sim.dt
	var pool := sim.bullets
	var normal_radius := pool.radius
	pool.radius = bomb_radius
	var wall := pool.cast_walls(sim.walls, x[i], y[i], dx, dy)
	var limit := pool.hit_t if wall else 1.0
	var spared := owner[i] if age[i] <= _grace else -1
	var victim := pool.cast_resting_tanks(sim.tanks, spared, x[i], y[i], dx, dy, limit)
	pool.radius = normal_radius
	x[i] += dx * limit
	y[i] += dy * limit
	if victim >= 0:
		sim.kill(victim, owner[i], sim.tanks[victim].x, sim.tanks[victim].y)
		detonate(sim, i)
	elif wall or age[i] >= _fuse:
		detonate(sim, i)


func _free_slot(tank: int) -> int:
	if count_of(tank) >= PER_TANK:
		return -1
	return active.find(0)


func _start(slot: int, kind: Type, tank: int, at_x: float, at_y: float) -> void:
	active[slot] = 1
	type[slot] = kind
	owner[slot] = tank
	serial[slot] = _next_serial
	_next_serial += 1
	age[slot] = 0
	x[slot] = at_x
	y[slot] = at_y
	prev_x[slot] = at_x
	prev_y[slot] = at_y


## Nesne biter; hâlâ ona bağlı silah (ikinci basış bekleyen) harcanmış olur.
func _remove(sim: Simulation, slot: int) -> void:
	active[slot] = 0
	var tank := sim.tanks[owner[slot]]
	if tank.remote == serial[slot]:
		tank.remote = -1
		tank.weapon = Weapon.Kind.NONE
