extends GutTest
## U-GEO-1: süpürmeli daire - dikdörtgen. 40 elle hesaplı durum ve örneklemeli bağımsız fuzz.
##
## Satır: [ad, px, py, dx, dy, r, vurur_mu, t, nx, ny]. Aksi yazılmadıkça dikdörtgen [0,1]x[0,1]
## ve r = 0.25 (ikilik tabanda tam: sınır durumları yuvarlamaya takılmaz).

const H := 0.7071067811865476  # kök(1/2)
const R := 0.25
const CASES: Array = [
	# Düz yüzler
	["sol yuz", -1.25, 0.5, 2.0, 0.0, R, true, 0.5, -1.0, 0.0],
	["sag yuz", 2.25, 0.5, -2.0, 0.0, R, true, 0.5, 1.0, 0.0],
	["ust yuz", 0.5, -1.25, 0.0, 2.0, R, true, 0.5, 0.0, -1.0],
	["alt yuz", 0.5, 2.25, 0.0, -2.0, R, true, 0.5, 0.0, 1.0],
	["egik sol yuz", -0.75, 0.25, 1.0, 0.5, R, true, 0.5, -1.0, 0.0],
	["yetisemez", -1.25, 0.5, 0.5, 0.0, R, false, 0.0, 0.0, 0.0],
	["tam adim sonunda", -1.25, 0.5, 1.0, 0.0, R, true, 1.0, -1.0, 0.0],
	["yandan gecer", -1.0, 2.0, 3.0, 0.0, R, false, 0.0, 0.0, 0.0],
	["uzaklasan isin", -1.0, 0.5, -1.0, 0.0, R, false, 0.0, 0.0, 0.0],
	["hareketsiz", -1.0, 0.5, 0.0, 0.0, R, false, 0.0, 0.0, 0.0],
	["ters capraz", -1.0, -1.0, 0.5, -0.5, R, false, 0.0, 0.0, 0.0],
	# Teğet
	["yuze teget", -1.0, -0.25, 3.0, 0.0, R, false, 0.0, 0.0, 0.0],
	["kil payi teget", -1.0, -0.249, 3.0, 0.0, R, true, 0.32588723, -0.08935323, -0.996],
	# Köşeler
	["kose sol ust", -1.0, -1.0, 1.0, 1.0, R, true, 0.82322330, -H, -H],
	["kose sag ust", 2.0, -1.0, -1.0, 1.0, R, true, 0.82322330, H, -H],
	["kose sag alt", 2.0, 2.0, -1.0, -1.0, R, true, 0.82322330, H, H],
	["kose sol alt", -1.0, 2.0, 1.0, -1.0, R, true, 0.82322330, -H, H],
	["kose bolgesinden siyirip gecer", -1.0, 0.6, 1.0, -1.0, R, false, 0.0, 0.0, 0.0],
	["kose yayina carpar", -1.0, 0.65, 1.0, -1.0, R, true, 0.8, -0.8, -0.6],
	["koseye varmadan durur", -1.0, -0.2, 0.8, 0.0, R, false, 0.0, 0.0, 0.0],
	["koseye varir", -1.0, -0.2, 1.0, 0.0, R, true, 0.85, -0.6, -0.8],
	# İçeride / temasta başlama
	["temasta yuze dogru", -0.1, 0.5, 1.0, 0.0, R, true, 0.0, -1.0, 0.0],
	["temasta uzaklasan", -0.1, 0.5, -1.0, 0.0, R, false, 0.0, 0.0, 0.0],
	["temasta ust", 0.5, -0.1, 0.0, 1.0, R, true, 0.0, 0.0, -1.0],
	["duvar icinde iceri", 0.1, 0.5, 1.0, 0.0, R, true, 0.0, -1.0, 0.0],
	["duvar icinde disari", 0.1, 0.5, -1.0, 0.0, R, false, 0.0, 0.0, 0.0],
	["sinirda iceri", -0.25, 0.5, 1.0, 0.0, R, true, 0.0, -1.0, 0.0],
	["sinirda disari", -0.25, 0.5, -1.0, 0.0, R, false, 0.0, 0.0, 0.0],
	["sinirda yuz boyunca kayar", -0.25, 0.5, 0.0, 0.2, R, false, 0.0, 0.0, 0.0],
	["kose temasinda iceri", -0.12, -0.16, 1.0, 0.0, R, true, 0.0, -0.6, -0.8],
	["kose temasinda uzaklasan", -0.12, -0.16, -1.0, 0.0, R, false, 0.0, 0.0, 0.0],
	["kose karesinden koseye", -0.2, -0.2, 1.0, 1.0, R, true, 0.02322330, -H, -H],
	["kose karesinden disari", -0.2, -0.2, -1.0, -1.0, R, false, 0.0, 0.0, 0.0],
	["kose karesinden yuze dogru", -0.2, -0.2, 1.0, 0.0, R, true, 0.05, -0.6, -0.8],
	# Yarıçapsız (ışın)
	["isin yuze", -1.0, 0.5, 2.0, 0.0, 0.0, true, 0.5, -1.0, 0.0],
	["isin iskalar", -1.0, 1.5, 3.0, 0.0, 0.0, false, 0.0, 0.0, 0.0],
	# Uç noktalar
	["dikeyde sinirdan gecer", 1.25, -1.0, 0.0, 3.0, R, false, 0.0, 0.0, 0.0],
	["dikeyde uca carpar", 1.2, -1.0, 0.0, 3.0, R, true, 0.28333333, 0.8, -0.6],
]


func _check(row: Array, x0: float, y0: float, x1: float, y1: float) -> void:
	var geom := Geom.new()
	var hit := geom.sweep_circle_aabb(row[1], row[2], row[3], row[4], row[5], x0, y0, x1, y1)
	assert_eq(hit, row[6], "%s: vurus" % row[0])
	if hit and row[6]:
		assert_almost_eq(geom.t, row[7], 1e-6, "%s: t" % row[0])
		assert_almost_eq(geom.nx, row[8], 1e-6, "%s: nx" % row[0])
		assert_almost_eq(geom.ny, row[9], 1e-6, "%s: ny" % row[0])


func test_hand_computed_cases_on_unit_box() -> void:
	for row: Array in CASES:
		_check(row, 0.0, 0.0, 1.0, 1.0)


func test_fast_bullet_does_not_skip_a_thin_wall() -> void:
	# Bir adımda 100 hücre: duvar [2, 2.5] yine de yakalanır.
	_check(["soldan", 0.0, 2.0, 100.0, 0.0, R, true, 0.0175, -1.0, 0.0], 2.0, 0.0, 2.5, 4.0)
	_check(["sagdan", 4.0, 2.0, -100.0, 0.0, R, true, 0.0125, 1.0, 0.0], 2.0, 0.0, 2.5, 4.0)
	_check(["uzun yol", 0.0, 2.0, 1000.0, 0.0, R, true, 0.00175, -1.0, 0.0], 2.0, 0.0, 2.5, 4.0)


func test_case_table_covers_forty_cases() -> void:
	assert_eq(CASES.size() + 3, 41)


func _distance_to_box(x: float, y: float) -> float:
	var dx := maxf(maxf(-x, x - 1.0), 0.0)
	var dy := maxf(maxf(-y, y - 1.0), 0.0)
	return sqrt(dx * dx + dy * dy)


func test_fuzz_agrees_with_dense_sampling() -> void:
	# Bağımsız yöntem: yol boyunca sık örnek al, kutuya uzaklık r altına iniyor mu bak.
	var geom := Geom.new()
	var rng := Pcg32.new(2024)
	var samples := 4000
	var failures: Array[String] = []
	for i in 3000:
		var r := 0.02 + rng.next_float() * 0.3
		var px := -1.5 + rng.next_float() * 4.0
		var py := -1.5 + rng.next_float() * 4.0
		if _distance_to_box(px, py) <= r:
			continue
		var dx := -3.0 + rng.next_float() * 6.0
		var dy := -3.0 + rng.next_float() * 6.0
		var first := -1.0
		var closest := INF
		for s in samples + 1:
			var f := float(s) / samples
			var d := _distance_to_box(px + dx * f, py + dy * f)
			closest = minf(closest, d)
			if first < 0.0 and d <= r:
				first = f
				break
		var hit := geom.sweep_circle_aabb(px, py, dx, dy, r, 0.0, 0.0, 1.0, 1.0)
		if first >= 0.0:
			if not hit or geom.t > first + 1e-9 or geom.t < first - 1.0 / samples - 1e-9:
				failures.append("i=%d beklenen~%f hit=%s t=%f" % [i, first, hit, geom.t])
			elif absf(_distance_to_box(px + dx * geom.t, py + dy * geom.t) - r) > 1e-9:
				failures.append("i=%d temas noktasi r uzaklikta degil" % i)
		elif hit and closest > r + 2.0 * (absf(dx) + absf(dy)) / samples:
			failures.append("i=%d sahte vurus t=%f en_yakin=%f r=%f" % [i, geom.t, closest, r])
	assert_eq(failures, [], "%s" % [failures.slice(0, 5)])
