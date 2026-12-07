class_name TankPhysics
extends RefCounted
## Tank hareketi, tank - duvar ve tank - tank çözümü (PHYSICS §5-§6). Motor fiziği kullanılmaz.

## Bir tick'te duvarlardan itme turu sayısı.
const ITERATIONS: int = 4
## Tank - tank ayrıştırma tur sınırı: zincirde her tur bindirmeyi yalnız bir kesir azaltır.
const TANK_ITERATIONS: int = 64
## Tanklar arası bu derinliğin altındaki bindirme temas sayılır (hücre).
const CONTACT_TOLERANCE: float = 1e-6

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
var _reverted: PackedByteArray = PackedByteArray()


static func from_config(config: Config) -> TankPhysics:
	var physics := TankPhysics.new()
	physics.half_length = config.get_float("tank.hull_length") / 2.0
	physics.half_width = config.get_float("tank.hull_width") / 2.0
	physics.speed_forward = config.get_float("tank.speed_forward")
	physics.speed_backward = config.get_float("tank.speed_backward")
	physics.turn_rate = deg_to_rad(config.get_float("tank.turn_rate_deg"))
	return physics


## Dön, ilerle, duvarlardan çık. Teğet hareket korunur, tank duvarda kayar.
## move_x/move_y doluysa yön modu, değilse klasik (turn/thrust) uygulanır.
func move(tank: TankState, input: InputFrame, walls: MazeWalls, dt: float) -> void:
	tank.save_pose()
	if tank.frozen:
		tank.vx = 0.0
		tank.vy = 0.0
		return
	var speed := 0.0
	if input.move_x != 0 or input.move_y != 0:
		speed = _steer(tank, atan2(input.move_y, input.move_x), dt)
	else:
		if input.turn != 0:
			tank.angle = wrapf(tank.angle + input.turn * turn_rate * dt, -PI, PI)
		if input.thrust > 0:
			speed = speed_forward
		elif input.thrust < 0:
			speed = -speed_backward
	speed *= tank.speed_scale
	if speed != 0.0:
		tank.x += cos(tank.angle) * speed * dt
		tank.y += sin(tank.angle) * speed * dt
	if not resolve_walls(tank, walls):
		tank.revert_pose()
		reverts += 1
	# Fare modunda kule gövdeden bağımsız olarak nişana anında bakar.
	if is_nan(input.aim_angle):
		tank.turret_angle = tank.angle
	else:
		tank.turret_angle = wrapf(input.aim_angle, -PI, PI)
	tank.vx = (tank.x - tank.prev_x) / dt
	tank.vy = (tank.y - tank.prev_y) / dt


## Yön modu: hedef yöne dönüşü uygular ve bu tick'in hızını döner (CONTROLS §2.2).
func _steer(tank: TankState, target: float, dt: float) -> float:
	if tank.instant_turn:
		tank.angle = wrapf(target, -PI, PI)
		return speed_forward
	var remaining := angle_difference(tank.angle, target)
	var turn := clampf(remaining, -turn_rate * dt, turn_rate * dt)
	tank.angle = wrapf(tank.angle + turn, -PI, PI)
	# Hizalanana kadar yavaş; arkaya dönerken yerinde döner.
	return speed_forward * clampf(cos(remaining - turn), 0.0, 1.0)


## Canlı tankları birbirinden ayırır; herkes hareket ettikten sonra çağrılır.
## İtme yarı yarıya paylaşılır; duvara dayalı tankın payı diğerine geçer. Çözülemeyen
## sıkışmada ilgili tanklar tick başı pozuna döner: kimse duvara ya da başkasına gömülmez.
func resolve_tanks(tanks: Array[TankState], walls: MazeWalls, dt: float) -> void:
	var count := tanks.size()
	var touched := false
	for iteration in TANK_ITERATIONS:
		var any := false
		for i in count:
			for j in range(i + 1, count):
				if _overlap_pair(tanks[i], tanks[j]):
					any = true
					touched = true
					_separate(tanks[i], tanks[j], walls)
		if not any:
			break
	if not touched:
		return
	_revert_unresolved(tanks, walls)
	for tank in tanks:
		if tank.alive:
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


## Çakışıyorlarsa true döner ve itmeyi (a için) _geom'da bırakır.
func _overlap_pair(a: TankState, b: TankState) -> bool:
	if not a.alive or not b.alive:
		return false
	var dx := a.x - b.x
	var dy := a.y - b.y
	# Çevrel çemberler değmiyorsa SAT'a gerek yok.
	if dx * dx + dy * dy >= 4.0 * (half_length * half_length + half_width * half_width):
		return false
	if not _geom.overlap_obb_obb(
		a.x,
		a.y,
		cos(a.angle),
		sin(a.angle),
		b.x,
		b.y,
		cos(b.angle),
		sin(b.angle),
		half_length,
		half_width
	):
		return false
	var depth_squared := _geom.push_x * _geom.push_x + _geom.push_y * _geom.push_y
	return depth_squared > CONTACT_TOLERANCE * CONTACT_TOLERANCE


func _separate(a: TankState, b: TankState, walls: MazeWalls) -> void:
	var push_x := _geom.push_x
	var push_y := _geom.push_y
	var a_blocked := _blocked(a, push_x * 0.5, push_y * 0.5, walls)
	var b_blocked := _blocked(b, -push_x * 0.5, -push_y * 0.5, walls)
	var a_share := 0.5
	if a_blocked and not b_blocked:
		a_share = 0.0
	elif b_blocked and not a_blocked:
		a_share = 1.0
	a.x += push_x * a_share
	a.y += push_y * a_share
	b.x -= push_x * (1.0 - a_share)
	b.y -= push_y * (1.0 - a_share)
	resolve_walls(a, walls)
	resolve_walls(b, walls)


## Tank (dx, dy) kadar itilse duvara girer mi?
func _blocked(tank: TankState, dx: float, dy: float, walls: MazeWalls) -> bool:
	var x := tank.x
	var y := tank.y
	tank.x += dx
	tank.y += dy
	var result := overlaps_walls(tank, walls)
	tank.x = x
	tank.y = y
	return result


## Hâlâ çakışanları tick başı pozuna döndürür. Her tur en az bir yeni tank döndürür;
## en kötü durumda herkes tick başındaki (geçerli) yerleşime döner.
func _revert_unresolved(tanks: Array[TankState], walls: MazeWalls) -> void:
	var count := tanks.size()
	_reverted.resize(count)
	_reverted.fill(0)
	var changed := true
	while changed:
		changed = false
		for i in count:
			if tanks[i].alive and overlaps_walls(tanks[i], walls):
				changed = _revert(tanks[i], i) or changed
			for j in range(i + 1, count):
				if _overlap_pair(tanks[i], tanks[j]):
					changed = _revert(tanks[i], i) or changed
					changed = _revert(tanks[j], j) or changed


func _revert(tank: TankState, index: int) -> bool:
	if _reverted[index] != 0:
		return false
	_reverted[index] = 1
	tank.revert_pose()
	reverts += 1
	return true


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
