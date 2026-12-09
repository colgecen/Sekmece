extends GutTest
## T-035: mermi görünümü (TANKS §3): renk, yüksek kontrast, kırılan iz, sekme kıvılcımı.


func _config() -> Config:
	return Config.load_default()


func _sim(seed_value: int) -> Simulation:
	var ratio := _config().get_float_pair("grid.wall_removal_ratio")
	var maze := Maze.from_seed(Vector2i(12, 7), seed_value, ratio)
	return Simulation.new(_config(), MazeWalls.build(maze, 0.07), seed_value)


func _view() -> BulletsView:
	return add_child_autofree(BulletsView.new())


func test_ball_is_ink_on_the_background_and_the_owner_is_the_ring() -> void:
	var view := _view()
	view.radius = 0.045
	# Koyu zeminde beyaz top; sahibini halka ve iz belirtir.
	assert_eq(view.fill_color(0), Color.WHITE)
	assert_eq(view.fill_color(1), view.fill_color(0))
	assert_eq(view.ring_color(0), TankPalette.default_for(0))
	assert_ne(view.ring_color(0), view.ring_color(1))
	assert_almost_eq(view.drawn_radius(), 0.045, 1e-9)
	view.high_contrast = true
	assert_eq(view.fill_color(0), Color.WHITE)
	assert_almost_eq(view.drawn_radius(), 0.045 * 1.25, 1e-9)


func test_ink_follows_the_background_brightness() -> void:
	assert_eq(Tokens.ink_for(Tokens.BG), Color.WHITE, "karanlık zemin: beyaz")
	assert_eq(Tokens.ink_for(Color("#F4F4F2")), Color.BLACK, "açık zemin: siyah")
	assert_eq(Tokens.ink_for(Color("#808080")), Color.BLACK, "orta gri: siyah daha okunur")
	# Her iki yönde de mürekkep zeminden en az 7:1 ayrışmalı (WCAG AAA).
	for background: Color in [Tokens.BG, Color("#F4F4F2"), Color("#202020"), Color("#E0E0E0")]:
		var ink := Tokens.ink_for(background)
		var light := maxf(Tokens.relative_luminance(ink), Tokens.relative_luminance(background))
		var dark := minf(Tokens.relative_luminance(ink), Tokens.relative_luminance(background))
		light += 0.05
		dark += 0.05
		assert_gte(light / dark, 7.0, "%s" % background)


func test_trail_keeps_at_most_six_points() -> void:
	var view := _view()
	var sim := _sim(1)
	sim.bullets.spawn(0.5, 0.5, 3.5, 0.0, 0)
	for tick in 60:
		sim.step([] as Array[InputFrame])
		view.on_tick(sim)
	assert_eq(view.trail(sim.bullets.id[0]).size(), 6)


## [a, b] parçası herhangi bir duvarın içine giriyor mu (sık örnekleme).
func _crosses_wall(walls: MazeWalls, a: Vector2, b: Vector2) -> bool:
	for s in 40:
		var p := a.lerp(b, (s + 0.5) / 40.0)
		for w in walls.count:
			if (
				p.x > walls.min_x[w]
				and p.x < walls.max_x[w]
				and p.y > walls.min_y[w]
				and p.y < walls.max_y[w]
			):
				return true
	return false


func test_trail_bends_at_bounces_and_never_cuts_through_walls() -> void:
	var rng := Pcg32.new(6)
	var bounces := 0
	var failures := 0
	for map_seed in 15:
		var view := _view()
		var sim := _sim(map_seed)
		var angle := rng.next_float() * TAU
		# Hızlı mermi: iz noktaları arasında birkaç sekme olur.
		sim.bullets.spawn(2.5, 2.5, cos(angle) * 12.0, sin(angle) * 12.0, 0)
		for tick in 240:
			sim.step([] as Array[InputFrame])
			view.on_tick(sim)
			bounces += sim.events.count
			var points := view.trail(sim.bullets.id[0])
			for i in points.size() - 1:
				if _crosses_wall(sim.walls, points[i], points[i + 1]):
					failures += 1
	assert_gt(bounces, 100)
	assert_eq(failures, 0)


func test_spark_lasts_two_frames_and_can_be_disabled() -> void:
	var view := _view()
	view.spark(1.0, 1.0)
	assert_eq(view.sparks_alive(), 1)
	# Kıvılcım doğduğu karede çizilir (olay, sonra refresh): 2 kare görünür, 3.'de yok.
	view.refresh(null, 0.0, 1.0 / 60.0)
	assert_eq(view.sparks_alive(), 1, "1. kare")
	view.refresh(null, 0.0, 1.0 / 60.0)
	assert_eq(view.sparks_alive(), 1, "2. kare")
	view.refresh(null, 0.0, 1.0 / 60.0)
	assert_eq(view.sparks_alive(), 0)
	view.sparks_enabled = false
	view.spark(1.0, 1.0)
	assert_eq(view.sparks_alive(), 0)


func test_drawn_trail_passes_through_the_bounce_point_on_every_tick() -> void:
	var rng := Pcg32.new(8)
	var missing := 0
	var bounces := 0
	for map_seed in 20:
		var view := _view()
		var sim := _sim(map_seed)
		var angle := rng.next_float() * TAU
		sim.bullets.spawn(2.5, 2.5, cos(angle) * 5.0, sin(angle) * 5.0, 0)
		for tick in 240:
			sim.step([] as Array[InputFrame])
			view.on_tick(sim)
			view.refresh(sim, 1.0, 0.0)
			var drawn := view.drawn_trail(0)
			for e in sim.events.count:
				bounces += 1
				if not drawn.has(Vector2(sim.events.x[e], sim.events.y[e])):
					missing += 1
	assert_gt(bounces, 50)
	assert_eq(missing, 0)
