extends GutTest
## Labirentin ekrana sığdırılması (T-014): her boyutta taşmaz, ortalanır, oran bozulmaz.

const AREA := Vector2(1280, 720)
const MARGIN := 24.0
const THICKNESS := 0.07


func test_every_allowed_size_fits_centred_and_touches_one_axis() -> void:
	var cfg := Config.load_default()
	var low := cfg.get_int_pair("grid.min_size")
	var high := cfg.get_int_pair("grid.max_size")
	var failures: Array[String] = []
	for w in range(low.x, high.x + 1):
		for h in range(low.y, high.y + 1):
			var fit := MazeFit.compute(Vector2i(w, h), THICKNESS, AREA, MARGIN)
			# Dış duvarlar çizgi üzerinde ortalıdır: harita her yanda kalınlığın yarısı taşar.
			var top_left := fit.origin + Vector2.ONE * (-THICKNESS / 2.0) * fit.scale
			var drawn := Vector2(w + THICKNESS, h + THICKNESS) * fit.scale
			var bottom_right := top_left + drawn
			var inside := (
				top_left.x >= MARGIN - 0.01
				and top_left.y >= MARGIN - 0.01
				and bottom_right.x <= AREA.x - MARGIN + 0.01
				and bottom_right.y <= AREA.y - MARGIN + 0.01
			)
			var centred := (top_left + bottom_right).distance_to(AREA) < 0.01
			var tight := (
				absf(drawn.x - (AREA.x - 2 * MARGIN)) < 0.01
				or absf(drawn.y - (AREA.y - 2 * MARGIN)) < 0.01
			)
			if not (inside and centred and tight):
				failures.append("%dx%d" % [w, h])
	assert_eq(failures, [], "%s" % [failures.slice(0, 8)])


func test_scale_matches_hand_calculation() -> void:
	# 8x5 @1280x720: min(1232 / 8.07, 672 / 5.07) = min(152.66, 132.54) = 132.54 px/hücre.
	var fit := MazeFit.compute(Vector2i(8, 5), THICKNESS, AREA, MARGIN)
	assert_almost_eq(fit.scale, 672.0 / 5.07, 0.001)


func test_wide_area_is_limited_by_height() -> void:
	var fit := MazeFit.compute(Vector2i(10, 10), 0.0, Vector2(2000, 500), 0.0)
	assert_almost_eq(fit.scale, 50.0, 1e-9)
	assert_almost_eq(fit.origin.x, 750.0, 0.001)
	assert_almost_eq(fit.origin.y, 0.0, 0.001)
