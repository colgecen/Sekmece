class_name Wreckage
extends Node2D
## Ölüm (TANKS §5): tank 6 parçaya ayrılır, parçalar duvarlardan seker ve solar; yerde yanık
## izi tur sonuna kadar kalır, üstünden kısa süre duman yükselir. Tamamen kozmetiktir: kendi
## rastgele üretecini kullanır ve simülasyona dokunmaz.

const TREAD := Color("#20242A")
const BARREL := Color("#3A4048")

## Duman temaya uyar (Effects.smoke_color).
const SCORCH_RADIUS: float = 0.2
const SMOKE_TIME: float = 1.5
const SMOKE_PUFFS: int = 5
## Parçanın duvara karşı daire yarıçapı (hücre).
const PIECE_RADIUS: float = 0.08
const SLOWEST: float = 0.5
const FASTEST: float = 2.0
const MOST_SPIN: float = 6.0
## Parçaların bu kadarı merminin gittiği yarıya savrulur.
const FORWARD_SHARE: float = 0.85
## Sekmede kalan hız (enerjinin %70'i kalır) ve sürtünme katsayısı (1/sn).
const BOUNCE_KEEP: float = 0.8367
const DRAG: float = 1.2
const MOST_PIECES: int = 64
const MOST_SCORCHES: int = 32
const RNG_STREAM: int = 0x57_52

## Yanık izleri tankların ve kutuların altında çizilir; BoardView bunu en alta koyar.
var ground: Node2D = Node2D.new()

var _walls: MazeWalls
var _caster: BulletPool
var _rng: Pcg32 = Pcg32.new(1, RNG_STREAM)
var _life: float = 2.5
# Parçalar (aynı sıralı diziler).
# Parça biçimi: yarı boylar (dikdörtgen) ya da y = 0 ise yarıçapı x olan daire. Çokgen yerine
# bunlar: draw_colored_polygon her karede yeniden üçgenler.
var _half: PackedVector2Array = PackedVector2Array()
var _colors: PackedColorArray = PackedColorArray()
var _at: PackedVector2Array = PackedVector2Array()
var _velocity: PackedVector2Array = PackedVector2Array()
var _angle: PackedFloat64Array = PackedFloat64Array()
var _spin: PackedFloat64Array = PackedFloat64Array()
var _age: PackedFloat64Array = PackedFloat64Array()
var _scorches: PackedVector2Array = PackedVector2Array()
var _smoke_at: PackedVector2Array = PackedVector2Array()
var _smoke_age: PackedFloat64Array = PackedFloat64Array()


## Yanık izi: açık zeminde hafif, koyu zeminde belirgin (delik gibi durmasın).
static func scorch_color() -> Color:
	return Color(0.0, 0.0, 0.0, 0.12 if Tokens.light else 0.5)


func _init() -> void:
	ground.draw.connect(_draw_ground)
	_caster = BulletPool.new(0, PIECE_RADIUS, 0)


## Kimsenin altına eklenmemiş yanık izi katmanı sahibiyle birlikte silinir.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(ground) and ground.get_parent() == null:
		ground.free()


func setup_round(walls: MazeWalls, config: Config) -> void:
	_walls = walls
	_life = config.get_float("effects.debris_life")
	clear()


func clear() -> void:
	_half.clear()
	_colors.clear()
	_at.clear()
	_velocity.clear()
	_angle.clear()
	_spin.clear()
	_age.clear()
	_scorches.clear()
	_smoke_at.clear()
	_smoke_age.clear()
	queue_redraw()
	ground.queue_redraw()


## `angle` gövde açısı, `push` merminin gittiği yön (sıfırsa her yöne).
func explode(x: float, y: float, angle: float, color: Color, push: Vector2) -> void:
	var centre := Vector2(x, y)
	# Gövde iki yarım, kule, namlu, iki palet: [yarı boylar, tank çerçevesindeki merkez, renk]
	var parts: Array[Array] = [
		[Vector2(0.09, 0.10), Vector2(0.09, 0.0), color],
		[Vector2(0.09, 0.10), Vector2(-0.09, 0.0), color.darkened(0.15)],
		[Vector2(0.085, 0.0), Vector2(-0.01, 0.0), color.lightened(0.12)],
		[Vector2(0.13, 0.025), Vector2(0.17, 0.0), BARREL],
		[Vector2(0.20, 0.035), Vector2(0.0, -0.105), TREAD],
		[Vector2(0.20, 0.035), Vector2(0.0, 0.105), TREAD],
	]
	for part in parts:
		_add_piece(centre, angle, part, push)
	if _scorches.size() < MOST_SCORCHES:
		_scorches.append(centre)
	for puff in SMOKE_PUFFS:
		_smoke_at.append(centre + Vector2(_between(-0.12, 0.12), _between(-0.08, 0.08)))
		# Sırayla yükselsinler diye farklı gecikmelerle.
		_smoke_age.append(-0.08 * puff)
	queue_redraw()
	ground.queue_redraw()


func refresh(delta: float) -> void:
	if _age.is_empty() and _smoke_age.is_empty():
		return
	for i in range(_age.size() - 1, -1, -1):
		_age[i] += delta
		if _age[i] >= _life:
			_remove_piece(i)
		else:
			_move_piece(i, delta)
	for i in range(_smoke_age.size() - 1, -1, -1):
		_smoke_age[i] += delta
		if _smoke_age[i] >= SMOKE_TIME:
			_smoke_age.remove_at(i)
			_smoke_at.remove_at(i)
	queue_redraw()


func piece_count() -> int:
	return _age.size()


func piece_position(i: int) -> Vector2:
	return _at[i]


func piece_velocity(i: int) -> Vector2:
	return _velocity[i]


func scorch_count() -> int:
	return _scorches.size()


func smoke_count() -> int:
	return _smoke_age.size()


func _between(low: float, high: float) -> float:
	return low + (high - low) * _rng.next_float()


func _add_piece(centre: Vector2, angle: float, part: Array, push: Vector2) -> void:
	if _age.size() >= MOST_PIECES:
		_remove_piece(0)
	var offset: Vector2 = (part[1] as Vector2).rotated(angle)
	# Duvara yaslı tankın parçası duvarın içinde doğmasın: merkezden süpürülür.
	var start := centre + offset
	if _walls != null and _caster.cast_walls(_walls, centre.x, centre.y, offset.x, offset.y):
		start = centre + offset * _caster.hit_t
	var heading := _between(0.0, TAU)
	if push != Vector2.ZERO and _rng.next_float() < FORWARD_SHARE:
		heading = push.angle() + _between(-PI / 2.0, PI / 2.0)
	_half.append(part[0])
	_colors.append(part[2])
	_at.append(start)
	_velocity.append(Vector2.from_angle(heading) * _between(SLOWEST, FASTEST))
	_angle.append(angle)
	_spin.append(_between(-MOST_SPIN, MOST_SPIN))
	_age.append(0.0)


func _remove_piece(i: int) -> void:
	_half.remove_at(i)
	_colors.remove_at(i)
	_at.remove_at(i)
	_velocity.remove_at(i)
	_angle.remove_at(i)
	_spin.remove_at(i)
	_age.remove_at(i)


func _move_piece(i: int, delta: float) -> void:
	var at := _at[i]
	var velocity := _velocity[i]
	var step := velocity * delta
	if _walls != null and _caster.cast_walls(_walls, at.x, at.y, step.x, step.y):
		var normal := Vector2(_caster.hit_nx, _caster.hit_ny)
		at += step * _caster.hit_t + normal * 0.001
		velocity = velocity.bounce(normal) * BOUNCE_KEEP
		_spin[i] = -_spin[i]
	else:
		at += step
	var slowed := exp(-DRAG * delta)
	_at[i] = at
	_velocity[i] = velocity * slowed
	_angle[i] += _spin[i] * delta
	_spin[i] *= slowed


func _draw() -> void:
	for i in _age.size():
		draw_set_transform(_at[i], _angle[i])
		var color := Color(_colors[i], 1.0 - _age[i] / _life)
		var half := _half[i]
		if half.y == 0.0:
			draw_circle(Vector2.ZERO, half.x, color)
		else:
			draw_rect(Rect2(-half, half * 2.0), color)
	draw_set_transform(Vector2.ZERO)
	for i in _smoke_age.size():
		var age := _smoke_age[i]
		if age < 0.0:
			continue
		var grown := age / SMOKE_TIME
		var at := _smoke_at[i] + Vector2(0.0, -0.3 * grown)
		draw_circle(at, 0.03 + 0.07 * grown, Color(Tokens.smoke(), 0.45 * (1.0 - grown)))


func _draw_ground() -> void:
	for at in _scorches:
		ground.draw_set_transform(at, 0.0, Vector2(1.0, 0.75))
		ground.draw_circle(Vector2.ZERO, SCORCH_RADIUS, scorch_color())
	ground.draw_set_transform(Vector2.ZERO)
