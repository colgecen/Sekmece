class_name TankPhysics
extends RefCounted
## Tank hareketi ve tank - duvar çözümü (PHYSICS §5). Motor fiziği kullanılmaz.

## Bir tick'te duvarlardan itme turu sayısı.
const ITERATIONS: int = 4

var half_length: float = 0.0
var half_width: float = 0.0
var speed_forward: float = 0.0
var speed_backward: float = 0.0
## Radyan / saniye.
var turn_rate: float = 0.0
## Çözülemeyip tick başı pozuna döndürülen adım sayısı (tanı).
var reverts: int = 0

var _geom: Geom = Geom.new()
var _push_x: float = 0.0
var _push_y: float = 0.0


static func from_config(config: Config) -> TankPhysics:
	var physics := TankPhysics.new()
	physics.half_length = config.get_float("tank.hull_length") / 2.0
	physics.half_width = config.get_float("tank.hull_width") / 2.0
	physics.speed_forward = config.get_float("tank.speed_forward")
	physics.speed_backward = config.get_float("tank.speed_backward")
	physics.turn_rate = deg_to_rad(config.get_float("tank.turn_rate_deg"))
	return physics


## Klasik mod: dön, ilerle, duvarlardan çık. Teğet hareket korunur, tank duvarda kayar.
func move(tank: TankState, input: InputFrame, walls: MazeWalls, dt: float) -> void:
	tank.save_pose()
	if input.turn != 0:
		tank.angle = wrapf(tank.angle + input.turn * turn_rate * dt, -PI, PI)
	var speed := 0.0
	if input.thrust > 0:
		speed = speed_forward
	elif input.thrust < 0:
		speed = -speed_backward
	if speed != 0.0:
		tank.x += cos(tank.angle) * speed * dt
		tank.y += sin(tank.angle) * speed * dt
	tank.turret_angle = tank.angle
	if not resolve_walls(tank, walls):
		tank.revert_pose()
		reverts += 1
	tank.vx = (tank.x - tank.prev_x) / dt
	tank.vy = (tank.y - tank.prev_y) / dt


## Tankı çakıştığı duvarlardan iter. Tur sınırı içinde kurtulamazsa false döner.
## Her turda yalnız en derin çakışma çözülür: hizalı iç kenarlara takılmayı önler (PHYSICS §5).
func resolve_walls(tank: TankState, walls: MazeWalls) -> bool:
	for iteration in ITERATIONS:
		if not _find_deepest_overlap(tank, walls):
			return true
		tank.x += _push_x
		tank.y += _push_y
	return not _find_deepest_overlap(tank, walls)


## Tank şu anki pozunda herhangi bir duvarla çakışıyor mu?
func overlaps_walls(tank: TankState, walls: MazeWalls) -> bool:
	return _find_deepest_overlap(tank, walls)


## Çakışan duvar varsa true döner ve en uzun itmeyi _push_x/_push_y'ye yazar.
func _find_deepest_overlap(tank: TankState, walls: MazeWalls) -> bool:
	var cos_a := cos(tank.angle)
	var sin_a := sin(tank.angle)
	var extent_x := absf(cos_a) * half_length + absf(sin_a) * half_width
	var extent_y := absf(sin_a) * half_length + absf(cos_a) * half_width
	var width := walls.width
	var first_x := clampi(floori(tank.x - extent_x), 0, width - 1)
	var last_x := clampi(floori(tank.x + extent_x), 0, width - 1)
	var first_y := clampi(floori(tank.y - extent_y), 0, walls.height - 1)
	var last_y := clampi(floori(tank.y + extent_y), 0, walls.height - 1)
	var starts := walls.cell_start
	var items := walls.cell_items
	var min_x := walls.min_x
	var min_y := walls.min_y
	var max_x := walls.max_x
	var max_y := walls.max_y

	var deepest := 0.0
	for gy in range(first_y, last_y + 1):
		for gx in range(first_x, last_x + 1):
			var cell := gy * width + gx
			for k in range(starts[cell], starts[cell + 1]):
				var w := items[k]
				if (
					min_x[w] >= tank.x + extent_x
					or max_x[w] <= tank.x - extent_x
					or min_y[w] >= tank.y + extent_y
					or max_y[w] <= tank.y - extent_y
				):
					continue
				if _geom.overlap_obb_aabb(
					tank.x,
					tank.y,
					cos_a,
					sin_a,
					half_length,
					half_width,
					min_x[w],
					min_y[w],
					max_x[w],
					max_y[w]
				):
					var depth := _geom.push_x * _geom.push_x + _geom.push_y * _geom.push_y
					if depth > deepest:
						deepest = depth
						_push_x = _geom.push_x
						_push_y = _geom.push_y
	return deepest > 0.0
