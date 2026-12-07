class_name Specials
extends RefCounted
## Tek tek yönetilen özel mermiler (WEAPONS §2): frag bombası, güdümlü ve uzaktan füze.
## Sabit sayıda yuva; tick içinde bellek ayrılmaz. Tank başına aynı anda en çok 2 nesne.

enum Type { BOMB, HOMING, REMOTE }

const CAPACITY: int = 16
const PER_TANK: int = 2
## Bir tick'te füze için en çok sekme.
const MAX_BOUNCES: int = 8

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
var missile_radius: float = 0.0
var remote_radius: float = 0.0
## Güdümlü füzenin ömrü ve sahibine dokunmadığı süre (tick).
var missile_life: int = 0
var owner_grace: int = 0

var _next_serial: int = 0
var _target: PackedInt32Array = PackedInt32Array()
# Hedef tank başına yön alanı (füzeler paylaşır) ve kurulduğu hücre. Alan yalnız harita ve
# hedef hücreye bağlıdır: önbellek olması sonucu değiştirmez.
var _fields: Array[FlowField] = []
var _field_cell: PackedInt32Array = PackedInt32Array()
var _homing_speed: float = 0.0
var _homing_turn: float = 0.0
var _refresh_ticks: int = 1
var _remote_speed: float = 0.0
var _remote_turn: float = 0.0
var _remote_life: int = 0
var _blast: float = 0.0
var _half_length: float = 0.0
var _half_width: float = 0.0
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
	missile_radius = config.get_float("weapons.homing.radius")
	missile_life = roundi(config.get_float("weapons.homing.life") * hz)
	owner_grace = roundi(config.get_float("weapons.homing.owner_grace") * hz)
	_homing_speed = config.get_float("weapons.homing.speed")
	_homing_turn = deg_to_rad(config.get_float("weapons.homing.turn_rate_deg"))
	_refresh_ticks = config.get_int("weapons.homing.flow_refresh_ticks")
	remote_radius = config.get_float("weapons.rc.radius")
	_remote_speed = config.get_float("weapons.rc.speed")
	_remote_turn = deg_to_rad(config.get_float("weapons.rc.turn_rate_deg"))
	_remote_life = roundi(config.get_float("weapons.rc.life") * hz)
	_blast = config.get_float("weapons.rc.blast_radius")
	_half_length = config.get_float("tank.hull_length") / 2.0
	_half_width = config.get_float("tank.hull_width") / 2.0
	_target.resize(CAPACITY)
	_field_cell.resize(BulletPool.MAX_OWNERS)
	_field_cell.fill(-1)
	for i in BulletPool.MAX_OWNERS:
		_fields.append(FlowField.new())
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


## Namludan güdümlü füze atar; atılamazsa false.
func launch_homing(sim: Simulation, tank_index: int) -> bool:
	var slot := _launch_missile(sim, tank_index, Type.HOMING, _homing_speed, missile_radius)
	if slot >= 0:
		_retarget(sim, slot)
	return slot >= 0


## Namludan uzaktan kumandalı füze atar; atılamazsa false.
func launch_remote(sim: Simulation, tank_index: int) -> bool:
	var slot := _launch_missile(sim, tank_index, Type.REMOTE, _remote_speed, remote_radius)
	if slot >= 0:
		sim.tanks[tank_index].remote = serial[slot]
	return slot >= 0


## Merkezden namluya süpürerek füze doğurur; duvara dayalıysa seker. Yuva ya da -1.
func _launch_missile(
	sim: Simulation, tank_index: int, kind: Type, speed: float, radius: float
) -> int:
	var slot := _free_slot(tank_index)
	if slot < 0:
		return -1
	var tank := sim.tanks[tank_index]
	var dir_x := cos(tank.turret_angle)
	var dir_y := sin(tank.turret_angle)
	var reach := sim.gun.muzzle_offset
	var pool := sim.bullets
	var normal_radius := pool.radius
	pool.radius = radius
	var wall := pool.cast_walls(sim.walls, tank.x, tank.y, dir_x * reach, dir_y * reach)
	pool.radius = normal_radius
	var travel := reach * (pool.hit_t if wall else 1.0)
	_start(slot, kind, tank_index, tank.x + dir_x * travel, tank.y + dir_y * travel)
	vx[slot] = dir_x * speed
	vy[slot] = dir_y * speed
	if wall:
		x[slot] += pool.hit_nx * BulletPool.SKIN
		y[slot] += pool.hit_ny * BulletPool.SKIN
		_reflect(slot, pool.hit_nx, pool.hit_ny)
	sim.events.push(EventQueue.Type.FIRE, x[slot], y[slot], tank_index, -1)
	return slot


## Füzenin kovaladığı tank; yoksa -1.
func target_of(slot: int) -> int:
	return _target[slot]


## Bomba parçalanır; uzaktan füze yalnız yakınındakileri öldürür.
func detonate(sim: Simulation, slot: int) -> void:
	sim.events.push(EventQueue.Type.EXPLOSION, x[slot], y[slot], owner[slot], type[slot])
	if type[slot] == Type.REMOTE:
		_blast_nearby(sim, slot)
		_remove(sim, slot)
		return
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


## `inputs`: uzaktan füzeyi sahibinin tuşları yönlendirir.
func update(sim: Simulation, inputs: Array[InputFrame]) -> void:
	for i in CAPACITY:
		if active[i] == 0:
			continue
		if type[i] == Type.BOMB:
			_update_bomb(sim, i)
		elif type[i] == Type.HOMING:
			_update_homing(sim, i)
		else:
			_update_remote(sim, i, inputs[owner[i]])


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
	var shield := pool.cast_shields(sim.tanks, x[i], y[i], dx, dy, limit, spared)
	if shield >= 0:
		# Kalkan bombayı patlatmaz, geri yollar. Kalan süre de uçulur: iki kalkan arasında
		# kalan bomba olduğu yerde donmasın.
		var rest := sim.dt * (1.0 - pool.hit_t)
		x[i] += dx * pool.hit_t
		y[i] += dy * pool.hit_t
		_reflect(i, pool.hit_nx, pool.hit_ny)
		var back := pool.cast_walls(sim.walls, x[i], y[i], vx[i] * rest, vy[i] * rest)
		var share := pool.hit_t if back else 1.0
		x[i] += vx[i] * rest * share
		y[i] += vy[i] * rest * share
		pool.radius = normal_radius
		if back or age[i] >= _fuse:
			detonate(sim, i)
		return
	var victim := pool.cast_resting_tanks(sim.tanks, spared, x[i], y[i], dx, dy, limit)
	pool.radius = normal_radius
	x[i] += dx * limit
	y[i] += dy * limit
	if victim >= 0:
		sim.kill(victim, owner[i], sim.tanks[victim].x, sim.tanks[victim].y)
		detonate(sim, i)
	elif wall or age[i] >= _fuse:
		detonate(sim, i)


func _update_homing(sim: Simulation, i: int) -> void:
	age[i] += 1
	if age[i] > missile_life:
		_remove(sim, i)
		return
	prev_x[i] = x[i]
	prev_y[i] = y[i]
	if age[i] % _refresh_ticks == 0:
		_retarget(sim, i)
	_steer(sim, i)
	_fly(sim, i, owner_grace, missile_radius)


func _update_remote(sim: Simulation, i: int, input: InputFrame) -> void:
	age[i] += 1
	if age[i] > _remote_life:
		_remove(sim, i)
		return
	prev_x[i] = x[i]
	prev_y[i] = y[i]
	var pilot := sim.tanks[owner[i]]
	# Pilot ölmüşse ya da bağ kopmuşsa füze düz uçar.
	if pilot.alive and pilot.remote == serial[i]:
		if input.move_x != 0 or input.move_y != 0:
			_turn_toward(i, atan2(input.move_y, input.move_x), _remote_turn * sim.dt)
		elif input.turn != 0:
			var heading := atan2(vy[i], vx[i]) + input.turn * _remote_turn * sim.dt
			_turn_toward(i, heading, _remote_turn * sim.dt)
	_fly(sim, i, owner_grace, remote_radius)


## Gövdesi patlama yarıçapına giren herkes ölür (sahibi dahil); duvar arkası korunur.
func _blast_nearby(sim: Simulation, slot: int) -> void:
	for index in sim.tanks.size():
		var tank := sim.tanks[index]
		if not tank.alive:
			continue
		var dx := x[slot] - tank.x
		var dy := y[slot] - tank.y
		var c := cos(tank.angle)
		var s := sin(tank.angle)
		var local_x := dx * c + dy * s
		var local_y := dy * c - dx * s
		var near_x := clampf(local_x, -_half_length, _half_length)
		var near_y := clampf(local_y, -_half_width, _half_width)
		var out_x := local_x - near_x
		var out_y := local_y - near_y
		if out_x * out_x + out_y * out_y > _blast * _blast:
			continue
		# Patlama merkezinden gövdenin en yakın noktasına açık yol olmalı.
		var to_x := tank.x + near_x * c - near_y * s - x[slot]
		var to_y := tank.y + near_x * s + near_y * c - y[slot]
		if not _walled_off(sim, x[slot], y[slot], to_x, to_y):
			sim.kill(index, owner[slot], tank.x, tank.y)


func _walled_off(sim: Simulation, px: float, py: float, dx: float, dy: float) -> bool:
	var pool := sim.bullets
	var normal_radius := pool.radius
	pool.radius = BulletPool.SKIN
	var blocked := pool.cast_walls(sim.walls, px, py, dx, dy)
	pool.radius = normal_radius
	return blocked


## Sahibine labirent yoluyla en yakın canlı rakibi seçer.
func _retarget(sim: Simulation, i: int) -> void:
	var shooter := sim.tanks[owner[i]]
	var from := _cell(sim, shooter.x, shooter.y)
	var best := -1
	var best_distance := 0
	for index in sim.tanks.size():
		if index == owner[i] or not sim.tanks[index].alive:
			continue
		# Yol simetriktir: rakibe kurulan alanda sahibinin uzaklığı aranan uzaklıktır.
		var steps := _field_to(sim, index).distance(from)
		if best < 0 or steps < best_distance:
			best = index
			best_distance = steps
	_target[i] = best


## Tankın şu anki hücresine giden alan; hücre değişmediyse yeniden aranmaz.
func _field_to(sim: Simulation, index: int) -> FlowField:
	var tank := sim.tanks[index]
	var cell := _cell(sim, tank.x, tank.y)
	var key := cell.y * sim.walls.width + cell.x
	if _field_cell[index] != key:
		_field_cell[index] = key
		_fields[index].build(sim.walls.maze, cell)
	return _fields[index]


## Hız yönünü sınırlı dönüşle bir sonraki hücre merkezine (hedef hücrede hedefe) çevirir.
func _steer(sim: Simulation, i: int) -> void:
	var target := _target[i]
	if target < 0 or not sim.tanks[target].alive:
		return
	var here := _cell(sim, x[i], y[i])
	var aim_x := sim.tanks[target].x
	var aim_y := sim.tanks[target].y
	var field := _field_to(sim, target)
	if field.distance(here) > 0:
		var next := field.next_cell(here)
		aim_x = next.x + 0.5
		aim_y = next.y + 0.5
	_turn_toward(i, atan2(aim_y - y[i], aim_x - x[i]), _homing_turn * sim.dt)


func _turn_toward(i: int, desired: float, most: float) -> void:
	var heading := atan2(vy[i], vx[i])
	heading += clampf(angle_difference(heading, desired), -most, most)
	var speed := sqrt(vx[i] * vx[i] + vy[i] * vy[i])
	vx[i] = cos(heading) * speed
	vy[i] = sin(heading) * speed


## Füze uçuşu: duvarda seker, değdiği tankı öldürüp yok olur.
func _fly(sim: Simulation, i: int, spared_ticks: int, radius: float) -> void:
	var pool := sim.bullets
	var normal_radius := pool.radius
	pool.radius = radius
	var time_left := sim.dt
	var spared := owner[i] if age[i] <= spared_ticks else -1
	# Mermideki gibi tick başına tek kalkan yansıması (BulletPool._deflected).
	var deflected := false
	for bounce in MAX_BOUNCES:
		var dx := vx[i] * time_left
		var dy := vy[i] * time_left
		var wall := pool.cast_walls(sim.walls, x[i], y[i], dx, dy)
		var limit := pool.hit_t if wall else 1.0
		var nx := pool.hit_nx
		var ny := pool.hit_ny
		var shield := -1
		if not deflected:
			shield = pool.cast_shields(sim.tanks, x[i], y[i], dx, dy, limit, spared)
		if shield >= 0:
			deflected = true
			x[i] += dx * pool.hit_t
			y[i] += dy * pool.hit_t
			_reflect(i, pool.hit_nx, pool.hit_ny)
			time_left *= 1.0 - pool.hit_t
			continue
		var victim := pool.cast_resting_tanks(sim.tanks, spared, x[i], y[i], dx, dy, limit)
		x[i] += dx * limit
		y[i] += dy * limit
		if victim >= 0:
			sim.kill(victim, owner[i], sim.tanks[victim].x, sim.tanks[victim].y)
			sim.events.push(EventQueue.Type.EXPLOSION, x[i], y[i], owner[i], type[i])
			_remove(sim, i)
			break
		if not wall:
			break
		x[i] += nx * BulletPool.SKIN
		y[i] += ny * BulletPool.SKIN
		_reflect(i, nx, ny)
		time_left *= 1.0 - limit
		if time_left < BulletPool.MIN_TIME:
			break
	pool.radius = normal_radius


func _reflect(i: int, nx: float, ny: float) -> void:
	var along := vx[i] * nx + vy[i] * ny
	vx[i] -= 2.0 * along * nx
	vy[i] -= 2.0 * along * ny


func _cell(sim: Simulation, at_x: float, at_y: float) -> Vector2i:
	return Vector2i(
		clampi(floori(at_x), 0, sim.walls.width - 1), clampi(floori(at_y), 0, sim.walls.height - 1)
	)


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
