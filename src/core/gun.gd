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
	shoot_from_muzzle(
		index, tanks, walls, pool, events, tank.turret_angle, bullet_speed, pool.radius, 0
	)


## Namludan `angle` yönünde atar. `fragment_life` > 0 ise sınıra sayılmayan silah mermisi olur.
func shoot_from_muzzle(
	index: int,
	tanks: Array[TankState],
	walls: MazeWalls,
	pool: BulletPool,
	events: EventQueue,
	angle: float,
	speed: float,
	radius: float,
	fragment_life: int
) -> void:
	var tank := tanks[index]
	var dir_x := cos(angle)
	var dir_y := sin(angle)
	var reach_x := dir_x * muzzle_offset
	var reach_y := dir_y * muzzle_offset
	var speed_x := dir_x * speed
	var speed_y := dir_y * speed
	var normal_radius := pool.radius
	pool.radius = radius

	# Merkezden namluya süpür: duvara dayalıyken mermi duvarın ötesinde doğmasın.
	var wall := pool.cast_walls(walls, tank.x, tank.y, reach_x, reach_y)
	var limit := pool.hit_t if wall else 1.0
	var spawn_x := tank.x + reach_x * limit
	var spawn_y := tank.y + reach_y * limit
	var wall_nx := pool.hit_nx
	var wall_ny := pool.hit_ny
	events.push(EventQueue.Type.FIRE, spawn_x, spawn_y, index, -1)

	var victim := pool.cast_resting_tanks(tanks, index, tank.x, tank.y, reach_x, reach_y, limit)
	pool.radius = normal_radius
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
	if fragment_life > 0:
		pool.spawn_fragment(spawn_x, spawn_y, speed_x, speed_y, index, radius, fragment_life)
	else:
		pool.spawn(spawn_x, spawn_y, speed_x, speed_y, index)
