class_name Gun
extends RefCounted
## Ateş kuralları ve namlu doğuşu (PHYSICS §8).

## Aynı anda havada olabilecek mermi sayısı (tank başına).
var max_per_tank: int = 0
## İki atış arası en az tick.
var interval_ticks: int = 0
## Açıkken tuş basılı tutulunca seri atış; kapalıyken yalnız basış anında.
var auto_fire: bool = false
var bullet_speed: float = 0.0
## Namlu ucunun tank merkezine uzaklığı.
var muzzle_offset: float = 0.0


static func from_config(config: Config) -> Gun:
	var gun := Gun.new()
	gun.max_per_tank = config.get_int("bullet.max_per_tank")
	gun.interval_ticks = roundi(
		config.get_float("bullet.fire_interval") * config.get_int("sim.tick_hz")
	)
	gun.auto_fire = config.get_bool("bullet.auto_fire_default")
	gun.bullet_speed = config.get_float("bullet.speed")
	gun.muzzle_offset = config.get_float("bullet.muzzle_offset")
	return gun


## Bir tankın bu tick'teki ateş isteğini işler. Her tick her tank için bir kez çağrılır.
## `alive_at_tick_start`: aynı tick'te daha önce vurulan tank da ateşini yapabilsin (sıra
## avantajı olmasın).
func update(
	index: int,
	tanks: Array[TankState],
	input: InputFrame,
	walls: MazeWalls,
	pool: BulletPool,
	events: EventQueue,
	alive_at_tick_start: bool = false
) -> void:
	var tank := tanks[index]
	if tank.cooldown > 0:
		tank.cooldown -= 1
	var wants := input.fire_pressed or (auto_fire and input.fire)
	if not wants or not (tank.alive or alive_at_tick_start) or tank.cooldown > 0:
		return
	if pool.owned_by(index) >= max_per_tank or pool.count >= pool.capacity:
		return
	tank.cooldown = interval_ticks
	_shoot(index, tanks, walls, pool, events)


func _shoot(
	index: int, tanks: Array[TankState], walls: MazeWalls, pool: BulletPool, events: EventQueue
) -> void:
	var tank := tanks[index]
	var dir_x := cos(tank.turret_angle)
	var dir_y := sin(tank.turret_angle)
	var reach_x := dir_x * muzzle_offset
	var reach_y := dir_y * muzzle_offset
	var speed_x := dir_x * bullet_speed
	var speed_y := dir_y * bullet_speed

	# Merkezden namluya süpür: duvara dayalıyken mermi duvarın ötesinde doğmasın.
	var wall := pool.cast_walls(walls, tank.x, tank.y, reach_x, reach_y)
	var limit := pool.hit_t if wall else 1.0
	var spawn_x := tank.x + reach_x * limit
	var spawn_y := tank.y + reach_y * limit
	var wall_nx := pool.hit_nx
	var wall_ny := pool.hit_ny
	events.push(EventQueue.Type.FIRE, spawn_x, spawn_y, index, -1)

	var victim := pool.cast_resting_tanks(tanks, index, tank.x, tank.y, reach_x, reach_y, limit)
	if victim >= 0:
		# Aynı tick'te zaten vurulmuş tank listede yoktur: ölüm bir kez bildirilir.
		tanks[victim].alive = false
		events.push(EventQueue.Type.DEATH, tanks[victim].x, tanks[victim].y, victim, index)
		return

	if wall:
		spawn_x += wall_nx * BulletPool.SKIN
		spawn_y += wall_ny * BulletPool.SKIN
		var along := speed_x * wall_nx + speed_y * wall_ny
		speed_x -= 2.0 * along * wall_nx
		speed_y -= 2.0 * along * wall_ny
	pool.spawn(spawn_x, spawn_y, speed_x, speed_y, index)
