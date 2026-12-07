extends GutTest
## U-GEO-2: döndürülmüş dikdörtgen (tank) - eksen hizalı dikdörtgen (duvar) ayırma ekseni testi.
## 40 elle hesaplı durum; itme vektörü (MTV) tankı duvardan çıkaran en kısa harekettir.
##
## Satır: [ad, cx, cy, derece, çakışır_mı, itme_x, itme_y]. Tank yarı boyları 0.5 x 0.25.

const H := 0.7071067811865476
const HL := 0.5
const HW := 0.25
## Kutu [0,1]x[0,1] için.
const BOX_CASES: Array = [
	["sol", -0.25, 0.5, 0.0, true, -0.25, 0.0],
	["sag", 1.25, 0.5, 0.0, true, 0.25, 0.0],
	["ust", 0.5, -0.125, 0.0, true, 0.0, -0.125],
	["alt", 0.5, 1.125, 0.0, true, 0.0, 0.125],
	["ayri sol", -0.6, 0.5, 0.0, false, 0.0, 0.0],
	["degen sol", -0.5, 0.5, 0.0, false, 0.0, 0.0],
	["ayri ust", 0.5, -0.5, 0.0, false, 0.0, 0.0],
	["ayri capraz", -0.6, -0.4, 0.0, false, 0.0, 0.0],
	["degen kose", -0.5, -0.25, 0.0, false, 0.0, 0.0],
	["kose bindirme", -0.4, -0.2, 0.0, true, 0.0, -0.05],
	["90 sol", -0.125, 0.5, 90.0, true, -0.125, 0.0],
	["90 ust", 0.5, -0.375, 90.0, true, 0.0, -0.125],
	["90 ayri", -0.3, 0.5, 90.0, false, 0.0, 0.0],
	["90 alt", 0.5, 1.375, 90.0, true, 0.0, 0.125],
	["90 sag", 1.125, 0.5, 90.0, true, 0.125, 0.0],
	["180 sol", -0.25, 0.5, 180.0, true, -0.25, 0.0],
	["270 sol", -0.125, 0.5, 270.0, true, -0.125, 0.0],
	# 45 derece: eksen boyu yarı uzanım (0.5 + 0.25) * H = 0.5303300858899107
	["45 sol", -0.5, 0.5, 45.0, true, -0.0303300858899107, 0.0],
	["45 sol ayri", -0.54, 0.5, 45.0, false, 0.0, 0.0],
	["45 ust", 0.5, -0.5, 45.0, true, 0.0, -0.0303300858899107],
	["45 sag", 1.5, 0.5, 45.0, true, 0.0303300858899107, 0.0],
	["45 alt", 0.5, 1.5, 45.0, true, 0.0, 0.0303300858899107],
	# 30 derece: x uzanımı 0.5580127018922193, y uzanımı 0.4665063509461097
	["30 sol", -0.5, 0.5, 30.0, true, -0.0580127018922193, 0.0],
	["30 ust", 0.5, -0.4, 30.0, true, 0.0, -0.0665063509461097],
	["30 sol ayri", -0.6, 0.5, 30.0, false, 0.0, 0.0],
	# Yalnız tankın kendi ekseni ayırır / en kısa itme odur
	["u ekseni ayirir", -0.4, -0.4, 45.0, false, 0.0, 0.0],
	["u ekseni iter", -0.35, -0.35, 45.0, true, -0.0035533905932738, -0.0035533905932738],
	["-45 u ekseni iter", 1.35, -0.35, -45.0, true, 0.0035533905932738, -0.0035533905932738],
	["-45 ayri", 1.4, -0.4, -45.0, false, 0.0, 0.0],
	["v ekseni ayirir", 1.2, -0.2, 45.0, false, 0.0, 0.0],
	["v ekseni iter", 1.15, -0.15, 45.0, true, 0.0267766952966369, -0.0267766952966369],
	# İç içe
	["tam ortada", 0.5, 0.5, 0.0, true, 0.0, 0.75],
	["icte saga yakin", 0.7, 0.5, 0.0, true, 0.0, 0.75],
	["icte sag kenar", 0.9, 0.5, 0.0, true, 0.6, 0.0],
	["icte sol kenar", 0.1, 0.5, 0.0, true, -0.6, 0.0],
]
## İnce duvar [0,0.07]x[-2,2] için.
const WALL_CASES: Array = [
	["ince duvar soldan", -0.49, 0.0, 0.0, true, -0.01, 0.0],
	["ince duvar sagdan", 0.56, 0.0, 0.0, true, 0.01, 0.0],
	["ince duvar 90", -0.24, 0.0, 90.0, true, -0.01, 0.0],
	["ince duvar ayri", -0.51, 0.0, 0.0, false, 0.0, 0.0],
	["ince duvar 180 sagdan", 0.56, 1.0, 180.0, true, 0.01, 0.0],
]


func _check(row: Array, x0: float, y0: float, x1: float, y1: float) -> void:
	var geom := Geom.new()
	var angle := deg_to_rad(row[3])
	var overlap := geom.overlap_obb_aabb(
		row[1], row[2], cos(angle), sin(angle), HL, HW, x0, y0, x1, y1
	)
	assert_eq(overlap, row[4], "%s: cakisma" % row[0])
	if overlap and row[4]:
		assert_almost_eq(geom.push_x, row[5], 1e-9, "%s: itme x" % row[0])
		assert_almost_eq(geom.push_y, row[6], 1e-9, "%s: itme y" % row[0])


func test_hand_computed_cases() -> void:
	for row: Array in BOX_CASES:
		_check(row, 0.0, 0.0, 1.0, 1.0)
	for row: Array in WALL_CASES:
		_check(row, 0.0, -2.0, 0.07, 2.0)
	assert_eq(BOX_CASES.size() + WALL_CASES.size(), 40)


func test_fuzz_push_separates_and_is_not_longer_than_needed() -> void:
	var geom := Geom.new()
	var rng := Pcg32.new(77)
	var failures: Array[String] = []
	var overlaps := 0
	for i in 5000:
		var cx := -1.0 + rng.next_float() * 3.0
		var cy := -1.0 + rng.next_float() * 3.0
		var a := rng.next_float() * TAU
		var c := cos(a)
		var s := sin(a)
		if not geom.overlap_obb_aabb(cx, cy, c, s, HL, HW, 0.0, 0.0, 1.0, 1.0):
			continue
		overlaps += 1
		var px := geom.push_x
		var py := geom.push_y
		if geom.overlap_obb_aabb(cx + px, cy + py, c, s, HL, HW, 0.0, 0.0, 1.0, 1.0):
			failures.append("i=%d itme ayirmadi" % i)
		elif not geom.overlap_obb_aabb(
			cx + px * 0.99, cy + py * 0.99, c, s, HL, HW, 0.0, 0.0, 1.0, 1.0
		):
			failures.append("i=%d itme gereginden uzun" % i)
	assert_gt(overlaps, 1000, "fuzz yeterince cakisma uretmeli")
	assert_eq(failures, [], "%s" % [failures.slice(0, 5)])


func test_tank_against_tank_head_on() -> void:
	# İki eş tank, merkezler 0.9 arayla, aynı açıda: bindirme 1.0 - 0.9 = 0.1.
	var geom := Geom.new()
	assert_true(geom.overlap_obb_obb(0.0, 0.0, 1.0, 0.0, 0.9, 0.0, 1.0, 0.0, HL, HW))
	assert_almost_eq(geom.push_x, -0.1, 1e-9)
	assert_almost_eq(geom.push_y, 0.0, 1e-9)


func test_tank_against_tank_side_by_side_and_apart() -> void:
	var geom := Geom.new()
	assert_true(geom.overlap_obb_obb(0.0, 0.4, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, HL, HW))
	assert_almost_eq(geom.push_y, 0.1, 1e-9, "A, B'den uzağa itilir")
	assert_false(geom.overlap_obb_obb(0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 1.0, 0.0, HL, HW), "değen")
	assert_false(geom.overlap_obb_obb(0.0, 0.0, 1.0, 0.0, 3.0, 3.0, H, H, HL, HW), "uzak")


func test_tank_against_rotated_tank_t_shape() -> void:
	# B dik duruyor (x yarı uzanımı 0.25): merkez arası 0.7, bindirme 0.5 + 0.25 - 0.7 = 0.05.
	var geom := Geom.new()
	assert_true(geom.overlap_obb_obb(0.0, 0.0, 1.0, 0.0, 0.7, 0.0, 0.0, 1.0, HL, HW))
	assert_almost_eq(geom.push_x, -0.05, 1e-9)
	assert_almost_eq(geom.push_y, 0.0, 1e-9)
