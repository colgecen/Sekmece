class_name AimPath
extends Node2D
## Antrenman nişan yolu (SPEC §9): namludan çıkan merminin 3 sekmeye kadar gideceği yer.
## Çekirdeğin duvar süpürmesiyle hesaplanır (BulletTracer), tahmin değil.

## Yol bu sayıda duvar temasından sonra biter (3 sekme + son parça).
const HITS: int = 4
const WIDTH: float = 0.015
const ALPHA: float = 0.4
const MAX_LEGS: int = 400

var color: Color = Color.WHITE

var _tracer: BulletTracer
var _points: PackedVector2Array = PackedVector2Array()


func setup_round(config: Config, walls: MazeWalls, tank_color: Color) -> void:
	_tracer = BulletTracer.new(config, walls)
	color = tank_color
	_points.clear()
	queue_redraw()


## Silah tutarken (kendi nişanı ya da başka mermisi var) yol gösterilmez.
func refresh(tank: TankState) -> void:
	_points.clear()
	if tank.alive and tank.weapon == Weapon.Kind.NONE:
		_trace(tank)
	queue_redraw()


## Namlu noktası ve ardından duvar temasları.
func points() -> PackedVector2Array:
	return _points


func _trace(tank: TankState) -> void:
	_tracer.from_muzzle(tank.x, tank.y, tank.turret_angle)
	_points.append(Vector2(_tracer.x, _tracer.y))
	# Namlu duvara dayalıyken mermi daha doğarken sekmiştir: o da bir temas.
	var hits := _tracer.bounces
	for i in MAX_LEGS:
		_tracer.leg(1.0)
		if not _tracer.bounced:
			continue
		_points.append(Vector2(_tracer.x, _tracer.y))
		hits += 1
		if hits >= HITS:
			return


func _draw() -> void:
	if _points.size() > 1:
		draw_polyline(_points, Color(color, ALPHA), WIDTH, true)
