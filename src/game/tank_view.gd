class_name TankView
extends Node2D
## Bir tankın görünümü (TANKS §1, §4). Hücre biriminde çizilir, +X namlu yönü.
## Düğümler bir kez kurulur; her karede yalnız dönüşüm ve görünürlük güncellenir.

const TREAD := Color("#20242A")
const TREAD_MARK := Color("#2C3138")
const BARREL := Color("#3A4048")
const FLASH := Color("#FFF3B0")
## Palet tırtılı aralığı (hücre).
const MARK_SPACING: float = 0.08
const MARK_WIDTH: float = 0.025
const RECOIL_DEPTH: float = 0.03
const RECOIL_BACK: float = 0.08
const RECOIL_RETURN: float = 0.12
const FLASH_TIME: float = 0.04
const SPAWN_TIME: float = 0.25
const SPAWN_SCALE: float = 0.6
## Kontur kalınlığı (hücre): varsayılan boyda yaklaşık 1 px.
const OUTLINE: float = 0.01

var color: Color
## Kaçıncı tank (0 tabanlı); rozet ve desen buna göre seçilir.
var tank_index: int = 0
var hull: Node2D
var turret: Node2D
var flash: Polygon2D
var marker: Line2D
var shield: Line2D
var badge: TankBadge
var pattern: TankPattern

var _barrel: Node2D
var _marks: Array[Polygon2D] = []
var _travelled: float = 0.0
var _since_fire: float = INF
var _since_spawn: float = INF
var _marker_left: float = 0.0
var _marker_time: float = 0.0
# Kalkan halkası: nabız süresi ve son kaç tick'te yanıp söneceği.
var _shield_clock: float = 0.0
var _blink_ticks: int = 0


func setup(tank_color: Color, config: Config) -> void:
	color = tank_color
	_marker_time = config.get_float("effects.local_marker_time")
	_blink_ticks = roundi(
		config.get_float("weapons.shield.blink_last") * config.get_int("sim.tick_hz")
	)
	_build_hull()
	_build_turret()
	_build_marks()
	marker = Shapes.outline(Shapes.circle(Vector2.ZERO, 0.32), Tokens.TEXT, OUTLINE * 1.5)
	marker.visible = false
	add_child(marker)
	shield = Shapes.outline(Shapes.circle(Vector2.ZERO, 0.30), Color(color, 0.9), OUTLINE * 2.0)
	shield.visible = false
	# Halkanın içi soluk dolu: kalkanlı tank bir bakışta ayırt edilir (vuruş neden öldürmedi?).
	var bubble := Polygon2D.new()
	bubble.polygon = Shapes.circle(Vector2.ZERO, 0.30)
	bubble.color = Color(color, 0.16)
	shield.add_child(bubble)
	add_child(shield)


## Tur başı: büyüme animasyonu; yerel oyuncu 1 için halka işareti.
func spawn(mark_as_local: bool) -> void:
	_since_spawn = 0.0
	_marker_left = _marker_time if mark_as_local else 0.0
	_since_fire = INF


## Atış anı: geri tepme ve namlu alevi.
func fire() -> void:
	_since_fire = 0.0


## Namlunun şu an ne kadar geride olduğu (hücre).
func recoil() -> float:
	if _since_fire <= RECOIL_BACK:
		return RECOIL_DEPTH * _since_fire / RECOIL_BACK
	return RECOIL_DEPTH * maxf(1.0 - (_since_fire - RECOIL_BACK) / RECOIL_RETURN, 0.0)


## Tank durumundan görünümü günceller. `delta` animasyon süresidir (saniye).
func refresh(tank: TankState, alpha: float, delta: float) -> void:
	visible = tank.alive
	if not tank.alive:
		return
	_since_fire += delta
	_since_spawn += delta
	_marker_left -= delta
	var at := Interp.position(tank.prev_x, tank.prev_y, tank.x, tank.y, alpha)
	var heading := Interp.angle(tank.prev_angle, tank.angle, alpha)
	var moved := (at - position).dot(Vector2.from_angle(heading))
	# Yeniden doğuşta sıçrama tırtıla yansımasın.
	if absf(moved) < 0.5:
		_travelled += moved
	position = at
	hull.rotation = heading
	turret.rotation = Interp.angle(tank.prev_turret_angle, tank.turret_angle, alpha)
	_scroll_marks()
	_barrel.position.x = -recoil()
	flash.visible = _since_fire < FLASH_TIME
	var grown := clampf(_since_spawn / SPAWN_TIME, 0.0, 1.0)
	scale = Vector2.ONE * lerpf(SPAWN_SCALE, 1.0, grown)
	marker.visible = _marker_left > 0.0
	_shield_clock += delta
	# 2 Hz nabız; son saniyede yanıp söner (TANKS §4).
	var blinking := tank.shield_ticks <= _blink_ticks and fmod(_shield_clock, 0.2) < 0.1
	shield.visible = tank.shield_ticks > 0 and not blinking
	shield.modulate.a = 0.75 + 0.25 * sin(_shield_clock * TAU * 2.0)


func _scroll_marks() -> void:
	var offset := fposmod(-_travelled, MARK_SPACING)
	for i in _marks.size():
		@warning_ignore("integer_division")
		var slot := i / 2
		var x := -0.19 + slot * MARK_SPACING + offset
		_marks[i].position.x = x
		_marks[i].visible = x + MARK_WIDTH <= 0.19


func _build_hull() -> void:
	hull = Node2D.new()
	add_child(hull)
	for side: float in [-0.105, 0.105]:
		var tread := Shapes.polygon(Shapes.rounded_rect(Vector2(0.40, 0.07), 0.02), TREAD)
		tread.position.y = side
		hull.add_child(tread)
	for i in 10:
		var mark := Shapes.polygon(Shapes.rect(0.0, -0.03, MARK_WIDTH, 0.03), TREAD_MARK)
		mark.position.y = -0.105 if i % 2 == 0 else 0.105
		hull.add_child(mark)
		_marks.append(mark)
	var body := Shapes.rounded_rect(Vector2(0.36, 0.20), 0.04)
	hull.add_child(Shapes.polygon(body, color))
	# Burun şeridi: küçük ölçekte de ön yön okunsun.
	hull.add_child(Shapes.polygon(Shapes.rect(0.14, -0.075, 0.17, 0.075), color.lightened(0.2)))
	hull.add_child(Shapes.outline(body, color.darkened(0.35), OUTLINE))
	_scroll_marks()


## Erişilebilirlik: numara dik durur, desen kuleyle döner. İkisi de varsayılan kapalıdır.
func _build_marks() -> void:
	var dome_color := color.lightened(0.12)
	pattern = TankPattern.new()
	pattern.visible = false
	pattern.show_pattern(tank_index, dome_color)
	turret.add_child(pattern)
	badge = TankBadge.new()
	badge.position = TankPattern.CENTRE
	badge.show_number(tank_index + 1, dome_color)
	add_child(badge)


func set_marks(numbers: bool, patterns: bool) -> void:
	badge.visible = numbers
	pattern.visible = patterns


func _build_turret() -> void:
	turret = Node2D.new()
	add_child(turret)
	var dome := Shapes.circle(Vector2(-0.01, 0.0), 0.085)
	turret.add_child(Shapes.polygon(dome, color.lightened(0.12)))
	turret.add_child(Shapes.outline(dome, color.darkened(0.35), OUTLINE))
	_barrel = Node2D.new()
	turret.add_child(_barrel)
	_barrel.add_child(Shapes.polygon(Shapes.rect(0.04, -0.025, 0.30, 0.025), BARREL))
	_barrel.add_child(Shapes.polygon(Shapes.rect(0.26, -0.025, 0.30, 0.025), color.darkened(0.35)))
	flash = Shapes.polygon(
		PackedVector2Array([Vector2(0.30, -0.045), Vector2(0.42, 0.0), Vector2(0.30, 0.045)]), FLASH
	)
	flash.visible = false
	turret.add_child(flash)
