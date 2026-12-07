extends PhysicsTestBase
## S-BUL-4: tam köşe, köşeden 1e-6 yana, "L" ve "T" birleşimleri. Sızma yok, yansıma tutarlı.

const H := 0.7071067811865476
const SPEED := 3.5


## Mermiyi ilk sekmesine (ve ardından aynı temasın tamamlanmasına) kadar ilerletir.
## Dönen: [vx, vy] sekme sonrası. Her tick sızma denetlenir.
func _first_bounce(
	walls: MazeWalls, x: float, y: float, dx: float, dy: float, label: String
) -> PackedFloat64Array:
	var pool := _pool()
	var events := EventQueue.new()
	pool.spawn(x, y, dx * SPEED, dy * SPEED, 0)
	var bounced := false
	for tick in 600:
		events.clear()
		pool.step(walls, DT, events)
		assert_false(_penetrates(walls, pool.x[0], pool.y[0], _radius()), "%s sızdı" % label)
		if events.count > 0:
			bounced = true
			# İç köşede ikinci duvar bir sonraki tick'e kalabilir.
			events.clear()
			pool.step(walls, DT, events)
			break
	assert_true(bounced, "%s: hiç sekmedi" % label)
	assert_eq(pool.diag, 0, label)
	return PackedFloat64Array([pool.vx[0], pool.vy[0]])


## (3,3) noktasında dış köşesi sol üste bakan "L".
func _l_shape() -> MazeWalls:
	return _box(Vector2i(6, 6), [["v", 3, 3], ["h", 3, 3]])


func test_exact_corner_hit_reverses_velocity() -> void:
	var c := 3.0 - _thickness() / 2.0
	var out := _first_bounce(_l_shape(), c - 1.0, c - 1.0, H, H, "tam köşe")
	assert_almost_eq(out[0], -H * SPEED, 1e-9)
	assert_almost_eq(out[1], -H * SPEED, 1e-9)


func test_offset_from_corner_deflects_by_the_analytic_angle() -> void:
	# Köşeden e kadar yandan gelen ışın, köşe dairesine temas normali ile asin(e/r) açı yapar;
	# yansıyan hız, geliş yönünün tersinden 2*asin(e/r) sapar.
	var c := 3.0 - _thickness() / 2.0
	for e: float in [1e-6, -1e-6, 0.01, -0.01, 0.03]:
		var x := c - H + (-H) * e
		var y := c - H + H * e
		var out := _first_bounce(_l_shape(), x, y, H, H, "yana %s" % e)
		var deviation := atan2(out[0] * -H - out[1] * -H, out[0] * -H + out[1] * -H)
		assert_almost_eq(absf(deviation), 2.0 * asin(absf(e) / _radius()), 1e-6, "e=%s" % e)


func test_inner_corner_of_l_returns_the_bullet() -> void:
	# L'nin iç köşesi (3,3)'ün sağ altı: iki yüze aynı anda 45 derece.
	var inner := 3.0 + _thickness() / 2.0 + _radius()
	var out := _first_bounce(_l_shape(), inner + 0.4, inner + 0.4, -H, -H, "L iç köşe")
	assert_almost_eq(out[0], H * SPEED, 1e-9)
	assert_almost_eq(out[1], H * SPEED, 1e-9)


## y=3 çizgisinde yatay duvar (x 2..4) ve ortasından aşağı inen gövde (x=3, y 3..4).
func _t_shape() -> MazeWalls:
	return _box(Vector2i(6, 6), [["h", 2, 3], ["h", 3, 3], ["v", 3, 3]])


func test_flat_side_of_t_junction_acts_like_a_flat_wall() -> void:
	# Gövdenin üstüne denk gelen noktalar: gövde ucu yüzde pürüz yaratmamalı.
	var half := _thickness() / 2.0
	var r := _radius()
	for offset: float in [-half - r, -half, 0.0, half, half + r, 0.02, -0.02]:
		var hit_x := 3.0 + offset
		var hit_y := 3.0 - half - r
		var out := _first_bounce(_t_shape(), hit_x - 0.5, hit_y - 0.5, H, H, "T üst %s" % offset)
		assert_almost_eq(out[0], H * SPEED, 1e-9, "offset=%s vx" % offset)
		assert_almost_eq(out[1], -H * SPEED, 1e-9, "offset=%s vy" % offset)


func test_inner_corners_of_t_junction_return_the_bullet() -> void:
	var d := _thickness() / 2.0 + _radius()
	var right := _first_bounce(_t_shape(), 3.0 + d + 0.4, 3.0 + d + 0.4, -H, -H, "T sağ iç")
	assert_almost_eq(right[0], H * SPEED, 1e-9)
	assert_almost_eq(right[1], H * SPEED, 1e-9)
	var left := _first_bounce(_t_shape(), 3.0 - d - 0.4, 3.0 + d + 0.4, H, -H, "T sol iç")
	assert_almost_eq(left[0], -H * SPEED, 1e-9)
	assert_almost_eq(left[1], H * SPEED, 1e-9)


func test_fuzz_aimed_at_wall_ends_never_leaks() -> void:
	# Tüm duvar uçlarının yakınına nişan: köşe kodu en çok burada zorlanır.
	var rng := Pcg32.new(404)
	var events := EventQueue.new()
	var failures: Array[String] = []
	var diag := 0
	var shots := 0
	for map_seed in 15:
		var walls := _map(Vector2i(12, 7), map_seed)
		for w in walls.count:
			for i in 8:
				var tx := walls.min_x[w] if i % 2 == 0 else walls.max_x[w]
				var ty := walls.min_y[w] if i % 4 < 2 else walls.max_y[w]
				if i >= 4:
					tx += (rng.next_float() - 0.5) * 2.0 * _radius()
					ty += (rng.next_float() - 0.5) * 2.0 * _radius()
				var angle := rng.next_float() * TAU
				var x := tx - cos(angle) * 0.2
				var y := ty - sin(angle) * 0.2
				if x < 0.0 or y < 0.0 or x > walls.width or y > walls.height:
					continue
				if _clearance(walls, x, y) <= _radius():
					continue
				shots += 1
				var pool := _pool()
				pool.spawn(x, y, cos(angle) * SPEED, sin(angle) * SPEED, 0)
				for tick in 40:
					events.clear()
					pool.step(walls, DT, events)
					if _penetrates(walls, pool.x[0], pool.y[0], _radius()):
						failures.append("map=%d duvar=%d i=%d tick=%d" % [map_seed, w, i, tick])
						break
				diag += pool.diag
	assert_gt(shots, 2000, "yeterli atış: %d" % shots)
	assert_eq(failures, [], "%s" % [failures.slice(0, 5)])
	assert_eq(diag, 0)
