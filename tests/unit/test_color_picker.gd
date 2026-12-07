extends GutTest
## T-054: palet + özel renk, V >= 0.35 sıkıştırma ve ΔE < 12 çakışma kuralı (TANKS §2).


func test_delta_e_matches_published_test_data() -> void:
	# Sharma, Wu, Dalal (2005) CIEDE2000 test çiftleri (Lab).
	var rows: Array = [
		[[50.0, 2.6772, -79.7751], [50.0, 0.0, -82.7485], 2.0425],
		[[50.0, 2.5, 0.0], [73.0, 25.0, -18.0], 27.1492],
		[[50.0, 2.5, 0.0], [50.0, 0.0, -2.5], 4.3065],
		[[60.2574, -34.0099, 36.2677], [60.4626, -34.1751, 39.4387], 1.2644],
		[[2.0776, 0.0795, -1.1350], [0.9033, -0.0636, -0.5514], 0.9082],
	]
	for row: Array in rows:
		assert_almost_eq(ColorRules.delta_e_lab(row[0], row[1]), row[2], 1e-4)


func test_palette_colours_do_not_conflict_with_each_other() -> void:
	for i in TankPalette.COLORS.size():
		for j in range(i + 1, TankPalette.COLORS.size()):
			var delta := ColorRules.delta_e(TankPalette.COLORS[i], TankPalette.COLORS[j])
			assert_gte(delta, ColorRules.MIN_DELTA, "%d-%d: %f" % [i, j, delta])


func test_too_dark_custom_colours_are_lifted() -> void:
	var lifted := ColorRules.clamp_custom(Color.from_hsv(0.6, 0.8, 0.1))
	assert_almost_eq(lifted.v, 0.35, 1e-3)
	assert_almost_eq(lifted.h, 0.6, 1e-2)
	var bright := Color.from_hsv(0.2, 0.5, 0.8)
	assert_eq(ColorRules.clamp_custom(bright), bright)


func test_washed_out_colours_are_flagged_but_white_is_fine() -> void:
	assert_true(ColorRules.is_washed_out(Color.from_hsv(0.0, 0.05, 0.6)))
	assert_false(ColorRules.is_washed_out(Color.from_hsv(0.0, 0.05, 0.95)))
	assert_false(ColorRules.is_washed_out(Color.from_hsv(0.0, 0.6, 0.6)))


func test_later_tank_with_a_similar_colour_moves_to_a_free_one() -> void:
	var blue := TankPalette.COLORS[7]
	var almost_blue := Color.from_hsv(blue.h + 0.005, blue.s, blue.v)
	var colors: Array[Color] = [blue, almost_blue, blue]
	var changed := ColorRules.resolve(colors)
	assert_eq(changed, [1, 2] as Array[int])
	assert_eq(colors[0], blue, "ilk gelen rengini korur")
	for i in 3:
		for j in range(i + 1, 3):
			assert_gte(ColorRules.delta_e(colors[i], colors[j]), ColorRules.MIN_DELTA)


func test_eight_identical_choices_end_up_distinct() -> void:
	var colors: Array[Color] = []
	for i in 8:
		colors.append(TankPalette.COLORS[0])
	ColorRules.resolve(colors)
	var unique := {}
	for color in colors:
		unique[color] = true
	assert_eq(unique.size(), 8)


func _chooser() -> ColorChooser:
	return add_child_autofree(ColorChooser.new())


func test_chooser_has_twelve_swatches_and_a_custom_button() -> void:
	var chooser := _chooser()
	assert_eq(chooser.swatches().size(), 12)
	watch_signals(chooser)
	chooser.swatches()[4].pressed.emit()
	assert_eq(chooser.color, TankPalette.COLORS[4])
	assert_signal_emitted(chooser, "color_chosen")
	assert_eq(chooser.selected_swatch(), 4)


func test_custom_sliders_give_a_clamped_colour() -> void:
	var chooser := _chooser()
	assert_false(chooser.custom_panel.visible)
	chooser.custom_button.pressed.emit()
	assert_true(chooser.custom_panel.visible)
	chooser.set_hsv(0.5, 0.9, 0.05)
	assert_almost_eq(chooser.color.v, 0.35, 1e-3)
	assert_eq(chooser.selected_swatch(), -1)
	chooser.set_hsv(0.5, 0.05, 0.6)
	assert_eq(chooser.warning_text(), tr("setup.color_washed"))
