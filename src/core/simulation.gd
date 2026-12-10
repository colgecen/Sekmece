class_name Simulation
extends RefCounted
## Oyunun deterministik çekirdeği. Durum yalnız step() ile değişir (PHYSICS §3, §11).
## Aynı ayar + harita + tohum + girdi dizisi = birebir aynı sonuç.

## Havadaki toplam mermi sınırı (silah parçaları için de pay bırakır).
const BULLET_CAPACITY: int = 256
## Sim'in rastgele akışı. Harita aynı tohumla varsayılan akıştan üretilir; ayrı akış olmasa
## doğuş yerleri labirent üretimine kilitlenirdi.
const RNG_STREAM: int = 0x51_4D
# FNV-1a 64-bit sabitleri (işaretli int karşılıkları).
const FNV_OFFSET: int = -3750763034362895579
const FNV_PRIME: int = 1099511628211

var dt: float = 0.0
var tick: int = 0
var walls: MazeWalls
var tanks: Array[TankState] = []
var bullets: BulletPool
## Son step()'in olayları; bir sonraki step() temizler.
var events: EventQueue = EventQueue.new()
var rng: Pcg32
var physics: TankPhysics
var gun: Gun
var pickups: Pickups
var laser: Laser
var specials: Specials
var weapons: WeaponSystem
var drill: Drill

var _alive_before: PackedByteArray = PackedByteArray()
var _shield_ticks: int = 0


func _init(config: Config, map: MazeWalls, seed_value: int) -> void:
	var tick_hz := config.get_int("sim.tick_hz")
	dt = 1.0 / tick_hz
	_shield_ticks = roundi(config.get_float("weapons.shield.duration") * tick_hz)
	walls = map
	rng = Pcg32.new(seed_value, RNG_STREAM)
	physics = TankPhysics.from_config(config)
	gun = Gun.from_config(config)
	pickups = Pickups.new(config)
	if config.get_bool("pickups.enabled"):
		pickups.kinds = Weapon.available()
	laser = Laser.new(config)
	specials = Specials.new(config)
	weapons = WeaponSystem.new(config)
	drill = Drill.new(config)
	bullets = BulletPool.new(
		BULLET_CAPACITY,
		config.get_float("bullet.radius"),
		roundi(config.get_float("bullet.lifetime") * tick_hz)
	)
	bullets.set_shield_radius(config.get_float("weapons.shield.radius"))
	bullets.set_hit_rules(
		physics.half_length,
		physics.half_width,
		roundi(config.get_float("bullet.self_hit_grace") * tick_hz)
	)


## Tankı ekler ve indeksini döner. Yerleşimin duvar ve tanklarla çakışmaması çağıranındır.
func add_tank(x: float, y: float, angle: float) -> int:
	var tank := TankState.new()
	tank.place(x, y, angle)
	tanks.append(tank)
	_alive_before.resize(tanks.size())
	return tanks.size() - 1


## Bir sabit adım. `inputs[i]` i numaralı tankın girdisidir.
func step(inputs: Array[InputFrame]) -> void:
	assert(inputs.size() >= tanks.size(), "her tank için girdi gerekli")
	events.clear()
	var count := tanks.size()
	# Tanklar: hareket + duvar, sonra birbirleri.
	for i in count:
		var tank := tanks[i]
		if tank.alive:
			weapons.prepare(tank, inputs[i])
			physics.move(tank, inputs[i], walls, dt)
		else:
			tank.save_pose()
	physics.resolve_tanks(tanks, walls, dt)
	# Ateş, sonra mermiler (yeni doğan mermi aynı tick'te ilerler).
	# Işın sayacı ateşten önce işler: yeni atılan ışın tam süresini alır.
	laser.update()
	for i in count:
		_alive_before[i] = 1 if tanks[i].alive else 0
	for i in count:
		weapons.fire(self, i, inputs[i], _alive_before[i] != 0)
	specials.update(self, inputs)
	drill.update(self, _alive_before)
	bullets.step(walls, dt, events, tanks)
	# Sayaç kutulardan önce: yeni alınan kalkan tam süresini yaşar.
	for tank in tanks:
		if tank.shield_ticks > 0:
			tank.shield_ticks -= 1
		if tank.drill_ticks > 0:
			tank.drill_ticks -= 1
	pickups.update(self)
	tick += 1


## Kutudan alınan silah eskisinin yerine geçer.
## Kalkan ve matkap elde tutulmaz: hemen başlar, ateş tuşu normal mermide kalır.
func give_weapon(index: int, kind: int) -> void:
	if kind == Weapon.Kind.SHIELD:
		tanks[index].shield_ticks = _shield_ticks
		kind = Weapon.Kind.NONE
	elif kind == Weapon.Kind.DRILL:
		tanks[index].drill_ticks = drill.duration_ticks
		kind = Weapon.Kind.NONE
	tanks[index].weapon = kind
	tanks[index].charging = false
	tanks[index].remote = -1
	tanks[index].ammo = weapons.gatling_bullets if kind == Weapon.Kind.GATLING else 0


## Tankı öldürür (zaten ölüyse bir şey yapmaz) ve olayı bildirir.
func kill(victim: int, killer: int, at_x: float, at_y: float) -> void:
	var tank := tanks[victim]
	if not tank.alive or tank.shield_ticks > 0 or tank.immortal:
		return
	tanks[victim].alive = false
	events.push(EventQueue.Type.DEATH, at_x, at_y, victim, killer)


func alive_count() -> int:
	var alive := 0
	for tank in tanks:
		if tank.alive:
			alive += 1
	return alive


## Tüm oyun durumunun 64-bit özeti (determinizm ve tekrar doğrulaması). Tick içinde çağrılmaz.
func state_hash() -> int:
	var data := StreamPeerBuffer.new()
	data.put_64(tick)
	data.put_64(rng.get_state())
	data.put_64(rng.get_inc())
	data.put_32(tanks.size())
	for tank in tanks:
		data.put_double(tank.x)
		data.put_double(tank.y)
		data.put_double(tank.angle)
		data.put_double(tank.turret_angle)
		data.put_double(tank.vx)
		data.put_double(tank.vy)
		data.put_u8(1 if tank.alive else 0)
		data.put_32(tank.cooldown)
		data.put_32(tank.weapon)
		data.put_u8(1 if tank.charging else 0)
		data.put_32(tank.remote)
		data.put_32(tank.ammo)
		data.put_u8(1 if tank.frozen else 0)
		data.put_32(tank.shield_ticks)
		data.put_32(tank.drill_ticks)
		data.put_u8(1 if tank.immortal else 0)
	data.put_32(bullets.count)
	for i in bullets.count:
		data.put_double(bullets.x[i])
		data.put_double(bullets.y[i])
		data.put_double(bullets.vx[i])
		data.put_double(bullets.vy[i])
		data.put_32(bullets.age[i])
		data.put_32(bullets.owner[i])
		data.put_double(bullets.radius_of(i))
		data.put_32(bullets.life_of(i))
		data.put_u8(1 if bullets.counted(i) else 0)
	for i in Specials.CAPACITY:
		if specials.active[i] != 0:
			data.put_32(i)
			data.put_32(specials.type[i])
			data.put_32(specials.owner[i])
			data.put_32(specials.age[i])
			data.put_32(specials.serial[i])
			data.put_32(specials.target_of(i))
			data.put_double(specials.x[i])
			data.put_double(specials.y[i])
			data.put_double(specials.vx[i])
			data.put_double(specials.vy[i])
	data.put_32(pickups.count)
	data.put_32(pickups.countdown)
	data.put_32(pickups.last_kind)
	for i in pickups.count:
		data.put_double(pickups.x[i])
		data.put_double(pickups.y[i])
		data.put_32(pickups.age[i])
	return fnv1a(data.data_array)


static func fnv1a(bytes: PackedByteArray) -> int:
	var value := FNV_OFFSET
	for byte in bytes:
		value = (value ^ byte) * FNV_PRIME
	return value
