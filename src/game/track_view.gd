class_name TrackView
extends Node2D
## Palet izleri (TANKS §6): tank başına iki ince çizgi, 3 saniyede solar. Noktalar sınırlıdır
## ve çizim Line2D'ye bırakılır (kare başına binlerce çizim çağrısı yapılmaz).

const WIDTH: float = 0.015
const ALPHA: float = 0.18
const LIFE: float = 3.0
## İki iz noktası arası en az yol (hücre).
const SPACING: float = 0.06
## Palet merkezinin gövde eksenine uzaklığı (TANKS §1).
const OFFSET: float = 0.105
## İzin yönü gövdeyi en çok bu hızla izler (rad/sn). Normal dönüşten hızlıdır; yalnız yön
## modundaki anlık dönüşü yumuşatır, yoksa iz tankın içinden sıçrardı.
const FOLLOW: float = 8.0
## Solmayı izleyen renk durağı sayısı.
const STOPS: int = 5
const COLOR := Color("#8B929B")

## Kapatılınca izler silinir (Görüntü > Palet izleri).
var enabled: bool = true:
	set(value):
		enabled = value
		if not value:
			_forget_all()

var _max_points: int = 200
var _lines: Array[Line2D] = []
var _points: Array[PackedVector2Array] = []
var _ages: Array[PackedFloat64Array] = []
# Tank başına izlerin yönü (NAN: henüz görülmedi).
var _headings: PackedFloat64Array = PackedFloat64Array()


func setup_round(tank_count: int, config: Config) -> void:
	_max_points = config.get_int("effects.track_max_points")
	for line in _lines:
		remove_child(line)
		line.queue_free()
	_lines.clear()
	_points.clear()
	_ages.clear()
	_headings.resize(tank_count)
	_headings.fill(NAN)
	for i in tank_count * 2:
		var line := Line2D.new()
		line.width = WIDTH
		line.antialiased = true
		var gradient := Gradient.new()
		var offsets := PackedFloat32Array()
		var colors := PackedColorArray()
		for stop in STOPS:
			offsets.append(float(stop) / (STOPS - 1))
			colors.append(Color(COLOR, 0.0))
		gradient.offsets = offsets
		gradient.colors = colors
		line.gradient = gradient
		add_child(line)
		_lines.append(line)
		_points.append(PackedVector2Array())
		_ages.append(PackedFloat64Array())


## Tankın `side` (0 sol, 1 sağ) izinin çizgisi.
func line(tank: int, side: int) -> Line2D:
	return _lines[tank * 2 + side]


func point_count(tank: int) -> int:
	return _points[tank * 2].size()


func refresh(sim: Simulation, delta: float) -> void:
	if not enabled:
		return
	for tank in sim.tanks.size():
		var state := sim.tanks[tank]
		var side := Vector2.from_angle(_follow(tank, state.angle, delta)).orthogonal() * OFFSET
		var centre := Vector2(state.x, state.y)
		for track in 2:
			var at := centre + (side if track == 0 else -side)
			_update(tank * 2 + track, at, state.alive, delta)


## Paletlerin ekseni: ileri ile geri aynı eksendir, bu yüzden yarım turluk dönüş sol ve sağ
## izin yerini değiştirmez.
func _follow(tank: int, angle: float, delta: float) -> float:
	var heading := _headings[tank]
	if is_nan(heading):
		heading = angle
	var off := angle_difference(heading, angle)
	if absf(off) > PI / 2.0:
		off = angle_difference(heading, angle + PI)
	heading += clampf(off, -FOLLOW * delta, FOLLOW * delta)
	_headings[tank] = heading
	return heading


func _update(i: int, at: Vector2, alive: bool, delta: float) -> void:
	var points := _points[i]
	var ages := _ages[i]
	var had := points.size()
	for k in ages.size():
		ages[k] += delta
	var expired := 0
	while expired < ages.size() and ages[expired] >= LIFE:
		expired += 1
	if expired > 0:
		points = points.slice(expired)
		ages = ages.slice(expired)
	# İlk görülen yer yalnız başlangıçtır; iz hareket edince doğar.
	var line := _lines[i]
	if not line.has_meta(&"last"):
		line.set_meta(&"last", at)
	var moved: bool = alive and at.distance_to(line.get_meta(&"last")) >= SPACING
	if moved:
		if points.is_empty():
			points.append(line.get_meta(&"last"))
			ages.append(0.0)
		points.append(at)
		ages.append(0.0)
		line.set_meta(&"last", at)
	while points.size() > _max_points:
		points.remove_at(0)
		ages.remove_at(0)
	_points[i] = points
	_ages[i] = ages
	if points.size() > 0 or had > 0:
		line.points = points
		_fade(line, ages)


## Renk durakları, o noktadaki izin yaşına göre saydamlaşır.
func _fade(line: Line2D, ages: PackedFloat64Array) -> void:
	if ages.is_empty():
		return
	for stop in STOPS:
		var k := roundi(float(stop) / (STOPS - 1) * (ages.size() - 1))
		line.gradient.set_color(stop, Color(COLOR, ALPHA * clampf(1.0 - ages[k] / LIFE, 0.0, 1.0)))


func _forget_all() -> void:
	_headings.fill(NAN)
	for i in _lines.size():
		_points[i] = PackedVector2Array()
		_ages[i] = PackedFloat64Array()
		_lines[i].points = PackedVector2Array()
		_lines[i].remove_meta(&"last")
