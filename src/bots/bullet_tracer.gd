class_name BulletTracer
extends RefCounted
## Merminin ileri yolunu çekirdeğin çözücüsüyle izler (BOTS §3). Tank bilmez.
## advance_ticks(): çekirdeğin kendisi, bit bit aynı. leg(): tick atmadan düz parçalar; çok daha
## hızlıdır, köşe sekmeleri kaotik olduğundan yalnız ilk birkaç sekmede güvenilir.

## Bir parçanın en uzun boyu (hücre): uzun parçada aday duvar kutusu büyür.
const SEGMENT: float = 0.5

var walls: MazeWalls
var radius: float = 0.0
var x: float = 0.0
var y: float = 0.0
var vx: float = 0.0
var vy: float = 0.0
## start() ya da from_muzzle() sonrası sekme sayısı.
var bounces: int = 0
## Son leg() duvarda mı bitti.
var bounced: bool = false

var _caster: BulletPool
var _bullet_speed: float = 0.0
var _muzzle: float = 0.0
var _events: EventQueue = EventQueue.new()


func _init(config: Config, map: MazeWalls) -> void:
	walls = map
	radius = config.get_float("bullet.radius")
	_bullet_speed = config.get_float("bullet.speed")
	_muzzle = config.get_float("bullet.muzzle_offset")
	_caster = BulletPool.new(1, radius, 1 << 30)


func start(px: float, py: float, velocity_x: float, velocity_y: float) -> void:
	x = px
	y = py
	vx = velocity_x
	vy = velocity_y
	bounces = 0
	bounced = false
	_caster.radius = radius


## Tankın namlusundan normal mermi (Gun.shoot_from_muzzle ile aynı doğuş).
func from_muzzle(tank_x: float, tank_y: float, angle: float) -> void:
	var dir_x := cos(angle)
	var dir_y := sin(angle)
	start(tank_x, tank_y, dir_x * _bullet_speed, dir_y * _bullet_speed)
	var wall := _caster.cast_walls(walls, tank_x, tank_y, dir_x * _muzzle, dir_y * _muzzle)
	var travel := _muzzle * (_caster.hit_t if wall else 1.0)
	x += dir_x * travel
	y += dir_y * travel
	if wall:
		_bounce()


## Çekirdek mermisiyle birebir aynı `ticks` adım atar.
func advance_ticks(ticks: int, dt: float) -> void:
	_caster.radius = radius
	_caster.spawn(x, y, vx, vy, 0)
	for tick in ticks:
		_events.clear()
		_caster.step(walls, dt, _events)
		bounces += _events.count
	x = _caster.x[0]
	y = _caster.y[0]
	vx = _caster.vx[0]
	vy = _caster.vy[0]
	_caster.remove(0)


## Düz bir parça ilerler: en çok `limit` saniye ve SEGMENT hücre. Geçen süreyi döner;
## parça duvarda bittiyse `bounced` doğrudur ve hız yansımıştır.
func leg(limit: float) -> float:
	var speed := sqrt(vx * vx + vy * vy)
	var time := limit if speed * limit <= SEGMENT else SEGMENT / speed
	var dx := vx * time
	var dy := vy * time
	bounced = false
	if not _caster.cast_walls(walls, x, y, dx, dy):
		x += dx
		y += dy
		return time
	var share := _caster.hit_t
	x += dx * share
	y += dy * share
	_bounce()
	return time * share


func _bounce() -> void:
	var nx := _caster.hit_nx
	var ny := _caster.hit_ny
	x += nx * BulletPool.SKIN
	y += ny * BulletPool.SKIN
	var along := vx * nx + vy * ny
	vx -= 2.0 * along * nx
	vy -= 2.0 * along * ny
	bounces += 1
	bounced = true
