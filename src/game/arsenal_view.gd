class_name ArsenalView
extends Node2D
## Silahlarla ilgili görünümler (hücre birimi): kutular, silah adı, lazer, bomba, füzeler.
## Kutuda ikon yoktur (WEAPONS §1): ne çıktığı alınınca tankın üstünde yazar.

const CRATE_HALF: float = 0.13
## Ad bu kadar saniye görünür; son POPUP_FADE saniyede solar ve POPUP_RISE hücre yükselir.
const POPUP_TIME: float = 1.2
const POPUP_FADE: float = 0.4
const POPUP_RISE: float = 0.12
const POPUP_FONT: int = 26
const POPUP_OUTLINE: int = 8
## Yazının tankın merkezinden boşluğu ve mermiden uzak sayılma payı (hücre).
const POPUP_GAP: float = 0.3
const POPUP_CLEAR: float = 0.15
## Nişan çizgisi soluk; atılan ışın dolu.
const PREVIEW_ALPHA: float = 0.35
const PREVIEW_WIDTH: float = 0.012
const BEAM_WIDTH: float = 0.035
const REMOTE_RING: float = 0.2
## Duvarda kalan delik izleri: en çok bu kadar nokta, aralarında en az bu uzaklık.
const MOST_HOLES: int = 600
const HOLE_SPACING: float = 0.02
## Matkap bitmeden bu kadar saniye önce çubuk yanıp söner.
const DRILL_BLINK: float = 1.0

## Işın, mermiler ve yazılar tankların üstünde çizilir; kutular altında kalır.
var overlay: Node2D = Node2D.new()
## Tank renkleri; boşsa varsayılan palet.
var colors: Array[Color] = []

var _sim: Simulation
var _previews: Array[PackedFloat64Array] = []
var _alpha: float = 1.0
var _popups: Array[Label] = []
var _popup_left: PackedFloat64Array = PackedFloat64Array()
var _holes: PackedVector2Array = PackedVector2Array()
# Tank başına yazının tanka göre yeri (alınırken seçilir) ve silah türü.
var _popup_side: PackedVector2Array = PackedVector2Array()
var _popup_kind: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	overlay.z_index = 1
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)


## Tema değişince: etiket renkleri ve çizimler yenilenir.
func restyle() -> void:
	for i in _popups.size():
		_paint_popup(i)
	queue_redraw()
	overlay.queue_redraw()


## Yeni tur: tank sayısı kadar ad etiketi.
func setup_round(sim: Simulation) -> void:
	_sim = sim
	for label in _popups:
		overlay.remove_child(label)
		label.queue_free()
	_popups.clear()
	_popup_left.resize(sim.tanks.size())
	_popup_left.fill(0.0)
	_popup_side.resize(sim.tanks.size())
	_popup_kind.resize(sim.tanks.size())
	_popup_kind.fill(Weapon.Kind.NONE)
	_previews.clear()
	_holes.clear()
	for i in sim.tanks.size():
		_previews.append(PackedFloat64Array())
	for i in sim.tanks.size():
		var label := Label.new()
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.add_theme_font_override("font", UiTheme.SEMIBOLD)
		label.add_theme_font_size_override("font_size", POPUP_FONT)
		label.add_theme_constant_override("outline_size", POPUP_OUTLINE)
		label.visible = false
		overlay.add_child(label)
		_popups.append(label)
	_redraw()


func on_events(sim: Simulation) -> void:
	for e in sim.events.count:
		if sim.events.type[e] == EventQueue.Type.PICKUP:
			var tank := sim.events.a[e]
			_popups[tank].text = tr(Weapon.KEYS[sim.events.b[e]])
			_popup_left[tank] = POPUP_TIME
			_popup_kind[tank] = sim.events.b[e]
			_paint_popup(tank)
			_popup_side[tank] = _clear_side(sim, tank)


func refresh(sim: Simulation, delta: float, alpha: float = 1.0) -> void:
	_sim = sim
	_alpha = alpha
	for i in _previews.size():
		var tank := sim.tanks[i]
		var aiming := tank.alive and tank.charging
		_previews[i] = sim.laser.trace(sim, i) if aiming else PackedFloat64Array()
	_mark_holes(sim)
	# Yazı hücre ölçeğiyle büyümesin: ana düğümün ölçeği geri alınır.
	var unscale := Vector2.ONE / global_scale
	for i in _popups.size():
		_popup_left[i] -= delta
		var label := _popups[i]
		label.visible = _popup_left[i] > 0.0 and sim.tanks[i].alive
		if label.visible:
			var faded := clampf(_popup_left[i] / POPUP_FADE, 0.0, 1.0)
			label.modulate.a = faded
			label.scale = unscale
			var area := _area_at(sim, i, _popup_side[i])
			label.position = area.position - Vector2(0.0, POPUP_RISE * (1.0 - faded))
	_redraw()


## Çubuğun şu an duvarın içinde kalan noktaları iz olarak saklanır.
func _mark_holes(sim: Simulation) -> void:
	for i in sim.tanks.size():
		var tank := sim.tanks[i]
		if not tank.alive or tank.drill_ticks <= 0:
			continue
		var forward := Vector2.from_angle(tank.turret_angle)
		var from := Vector2(tank.x, tank.y) + forward * sim.drill.start
		var steps := ceili(sim.drill.length / HOLE_SPACING)
		for step in steps + 1:
			var at := from + forward * sim.drill.length * step / steps
			if _holes.size() < MOST_HOLES and _in_wall(sim.walls, at) and not _marked(at):
				_holes.append(at)


func _marked(at: Vector2) -> bool:
	for hole in _holes:
		if hole.distance_squared_to(at) < HOLE_SPACING * HOLE_SPACING:
			return true
	return false


static func _in_wall(walls: MazeWalls, at: Vector2) -> bool:
	var cell := (
		clampi(floori(at.y), 0, walls.height - 1) * walls.width
		+ clampi(floori(at.x), 0, walls.width - 1)
	)
	for k in range(walls.cell_start[cell], walls.cell_start[cell + 1]):
		var w := walls.cell_items[k]
		if at.x >= walls.min_x[w] and at.x <= walls.max_x[w]:
			if at.y >= walls.min_y[w] and at.y <= walls.max_y[w]:
				return true
	return false


func hole_count() -> int:
	return _holes.size()


## Namlu ucundaki çubuk: zemine zıt mürekkep, sahibinin renginde kenar.
func _draw_drills() -> void:
	for i in _sim.tanks.size():
		var tank := _sim.tanks[i]
		if not tank.alive or tank.drill_ticks <= 0:
			continue
		var left := tank.drill_ticks * _sim.dt
		if left <= DRILL_BLINK and fmod(left, 0.2) < 0.08:
			continue
		var angle := Interp.angle(tank.prev_turret_angle, tank.turret_angle, _alpha)
		var forward := Vector2.from_angle(angle)
		var centre := Interp.position(tank.prev_x, tank.prev_y, tank.x, tank.y, _alpha)
		var from := centre + forward * _sim.drill.start
		var to := from + forward * _sim.drill.length
		var width := _sim.drill.radius * 2.0
		overlay.draw_line(from, to, _color(i), width + 0.024, true)
		overlay.draw_line(from, to, Tokens.ink_for(Tokens.BG), width, true)


func _redraw() -> void:
	queue_redraw()
	overlay.queue_redraw()


func popup_text(tank: int) -> String:
	return _popups[tank].text if _popups[tank].visible else ""


func popup_font_size(tank: int) -> int:
	return _popups[tank].get_theme_font_size("font_size")


func popup_alpha(tank: int) -> float:
	return _popups[tank].modulate.a


## Yazının hücre birimindeki kutusu.
func popup_area(tank: int) -> Rect2:
	var label := _popups[tank]
	return Rect2(label.position, label.get_minimum_size() * label.scale)


func _paint_popup(tank: int) -> void:
	if _popup_kind[tank] == Weapon.Kind.NONE:
		return
	var label := _popups[tank]
	label.add_theme_color_override("font_color", WeaponColors.fill(_popup_kind[tank]))
	label.add_theme_color_override("font_outline_color", WeaponColors.outline())


## Yazı tankın `side` yanında olsaydı kaplayacağı kutu; harita dışına taşmaz.
func _area_at(sim: Simulation, tank: int, side: Vector2) -> Rect2:
	var scale_now := Vector2.ONE / global_scale if is_inside_tree() else Vector2.ONE
	var size := _popups[tank].get_minimum_size() * scale_now
	var centre := Vector2(sim.tanks[tank].x, sim.tanks[tank].y)
	var middle := centre + side * (Vector2.ONE * POPUP_GAP + size / 2.0)
	var map := Vector2(sim.walls.width, sim.walls.height)
	var corner := (middle - size / 2.0).clamp(Vector2.ZERO, (map - size).max(Vector2.ZERO))
	return Rect2(corner, size)


## Üst, alt, sağ, sol içinden en az mermi olanı (eşitse bu sırayla ilki).
func _clear_side(sim: Simulation, tank: int) -> Vector2:
	var best := Vector2.UP
	var fewest := -1
	for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
		var area := _area_at(sim, tank, side).grow(POPUP_CLEAR)
		var found := 0
		for i in sim.bullets.count:
			if area.has_point(Vector2(sim.bullets.x[i], sim.bullets.y[i])):
				found += 1
		if fewest < 0 or found < fewest:
			best = side
			fewest = found
	return best


func preview_points(tank: int) -> PackedFloat64Array:
	return _previews[tank]


## Ekranda duran atılmış ışın (yoksa boş).
func beam_points(tank: int) -> PackedFloat64Array:
	if _sim == null or _sim.laser.beam_ticks(tank) == 0:
		return PackedFloat64Array()
	return _sim.laser.beam(tank)


func _color(tank: int) -> Color:
	return colors[tank] if tank < colors.size() else TankPalette.default_for(tank)


## İlk parça tank merkezinden değil namludan çizilir.
func _draw_path(points: PackedFloat64Array, color: Color, width: float) -> void:
	for p in points.size() / 2 - 1:
		var from := Vector2(points[p * 2], points[p * 2 + 1])
		var to := Vector2(points[p * 2 + 2], points[p * 2 + 3])
		if p == 0:
			from = from.move_toward(to, _sim.gun.muzzle_offset)
		overlay.draw_line(from, to, color, width, true)


## Havadaki özel mermilerin çizim konumları.
func special_positions() -> Array[Vector2]:
	var list: Array[Vector2] = []
	if _sim == null:
		return list
	var specials := _sim.specials
	for i in Specials.CAPACITY:
		if specials.active[i] != 0:
			list.append(_special_at(i))
	return list


func _special_at(i: int) -> Vector2:
	var specials := _sim.specials
	return Interp.position(
		specials.prev_x[i], specials.prev_y[i], specials.x[i], specials.y[i], _alpha
	)


## Bomba: sahibinin renginde halkalı koyu top. Füze: uçtuğu yöne bakan üçgen.
func _draw_specials() -> void:
	var specials := _sim.specials
	for i in Specials.CAPACITY:
		if specials.active[i] == 0:
			continue
		var at := _special_at(i)
		var tint := _color(specials.owner[i])
		if specials.type[i] == Specials.Type.BOMB:
			var r := specials.bomb_radius
			# Dolgu düz çizilir, yumuşatmayı halka yapar (BulletsView'daki gibi).
			overlay.draw_circle(at, r, Tokens.SURFACE_2)
			overlay.draw_arc(at, r, 0.0, TAU, 24, tint, 0.018, true)
		else:
			_draw_missile(at, atan2(specials.vy[i], specials.vx[i]), tint)
			if specials.type[i] == Specials.Type.REMOTE:
				# Yönettiğin füze kaybolmasın: çevresinde soluk halka.
				overlay.draw_arc(at, REMOTE_RING, 0.0, TAU, 32, Color(tint, 0.45), 0.015, true)


func _draw_missile(at: Vector2, heading: float, tint: Color) -> void:
	# Uç çarpışma yarıçapını az aşar: daha uzunu duvarın içine girmiş görünür.
	var length := _sim.specials.missile_radius * 1.6
	var forward := Vector2.from_angle(heading) * length
	var side := forward.orthogonal() * 0.55
	var points := PackedVector2Array(
		[at + forward, at - forward * 0.7 + side, at - forward * 0.7 - side]
	)
	overlay.draw_colored_polygon(points, tint)
	points.append(points[0])
	overlay.draw_polyline(points, Tokens.TEXT, 0.008, true)


func crate_count() -> int:
	return 0 if _sim == null else _sim.pickups.count


func _draw() -> void:
	if _sim == null:
		return
	# Delik izi: duvarın üstüne zemin rengi; duvar çekirdekte sağlamdır.
	for hole in _holes:
		draw_circle(hole, _sim.drill.radius, Tokens.BG)
	var pickups := _sim.pickups
	var side := Vector2.ONE * CRATE_HALF * 2.0
	for i in pickups.count:
		var corner := Vector2(pickups.x[i], pickups.y[i]) - side / 2.0
		var box := Rect2(corner, side)
		draw_rect(box, Tokens.SURFACE_2)
		draw_rect(box, Tokens.TEXT, false, 0.026)
		# İç işaret: kutunun ne olduğu küçük boyutta da okunsun.
		var inner := side * 0.32
		draw_rect(Rect2(box.get_center() - inner / 2.0, inner), Tokens.TEXT_MUTED)


func _draw_overlay() -> void:
	if _sim == null:
		return
	for i in _previews.size():
		if not _previews[i].is_empty():
			_draw_path(_previews[i], Color(_color(i), PREVIEW_ALPHA), PREVIEW_WIDTH)
		var beam := beam_points(i)
		if not beam.is_empty():
			_draw_path(beam, _color(i), BEAM_WIDTH)
	_draw_drills()
	_draw_specials()
