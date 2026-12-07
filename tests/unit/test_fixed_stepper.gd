extends GutTest
## Sabit adım biriktiricisi (PHYSICS §2): kare hızından bağımsız, titremesiz, sarmalsız.


func _stepper() -> FixedStepper:
	return FixedStepper.new(120, 8)


func test_sixty_hertz_gives_exactly_two_steps_every_frame() -> void:
	var stepper := _stepper()
	var uneven := 0
	for frame in 36000:
		if stepper.advance(1.0 / 60.0) != 2:
			uneven += 1
	assert_eq(uneven, 0, "10 dakikada tek bir 1/3 adımlı kare bile olmamalı")


func test_one_second_is_120_steps_at_common_refresh_rates() -> void:
	for hz: int in [30, 60, 75, 120, 144, 165, 240]:
		var stepper := _stepper()
		var steps := 0
		for frame in hz:
			steps += stepper.advance(1.0 / hz)
		assert_between(steps, 119, 120, "%d Hz" % hz)


func test_long_frame_is_clamped_to_max_steps() -> void:
	var stepper := _stepper()
	assert_eq(stepper.advance(1.0), 8, "sarmal engeli")
	assert_eq(stepper.advance(0.0), 0, "birikmiş borç kalmaz")


func test_alpha_is_the_leftover_fraction() -> void:
	var stepper := _stepper()
	assert_eq(stepper.advance(1.0 / 120.0 * 2.25), 2)
	assert_almost_eq(stepper.alpha(), 0.25, 1e-9)


func test_time_scale_only_scales_accumulation() -> void:
	var stepper := _stepper()
	var steps := 0
	for frame in 600:
		steps += stepper.advance(1.0 / 60.0, 0.3)
	assert_between(steps, 359, 360, "10 sn x 0.3 = 3 sn = 360 adım")
	assert_eq(stepper.dt, 1.0 / 120.0, "adım boyu değişmez")
