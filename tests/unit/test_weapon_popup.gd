extends GutTest
## T-110: alınan silahın adı büyük, silaha özel renkte, temaya göre kenarlı, mermisiz bir yerde
## belirir ve solarak kaybolur.

var _config: Config


func before_all() -> void:
	_config = Config.load_default()


func after_each() -> void:
	Tokens.apply(false)


func _contrast(a: Color, b: Color) -> float:
	var first := Tokens.relative_luminance(a) + 0.05
	var second := Tokens.relative_luminance(b) + 0.05
	return maxf(first, second) / minf(first, second)


func _view() -> Array:
	var walls := MazeWalls.build(
		Maze.from_seed(Vector2i(8, 5), 1, PackedFloat64Array([0.15, 0.25])), 0.08
	)
	var sim := Simulation.new(_config, walls, 1)
	sim.add_tank(3.5, 2.5, 0.0)
	var view := ArsenalView.new()
	add_child_autofree(view)
	# Oyundaki gibi hücre ölçekli: yazı ekranda sabit boydadır.
	view.scale = Vector2(150.0, 150.0)
	view.setup_round(sim)
	return [view, sim]


func _take(view: ArsenalView, sim: Simulation, kind: int) -> void:
	sim.events.clear()
	sim.events.push(EventQueue.Type.PICKUP, 3.5, 2.5, 0, kind)
	view.on_events(sim)


func test_the_edge_is_white_on_dark_and_black_on_light() -> void:
	assert_eq(WeaponColors.outline(), Color.WHITE)
	Tokens.apply(true)
	assert_eq(WeaponColors.outline(), Color.BLACK)


func test_every_weapon_has_its_own_readable_fill() -> void:
	for light: bool in [false, true]:
		Tokens.apply(light)
		var seen := {}
		for kind: int in Weapon.available():
			var fill := WeaponColors.fill(kind)
			assert_gte(
				_contrast(fill, WeaponColors.outline()), 4.5, "silah %d açık=%s" % [kind, light]
			)
			seen[fill.to_html()] = true
		assert_eq(seen.size(), Weapon.available().size(), "her silah ayrı renk")


func test_the_name_is_large_and_fades_out() -> void:
	var pair := _view()
	var view: ArsenalView = pair[0]
	var sim: Simulation = pair[1]
	_take(view, sim, Weapon.Kind.LASER)
	view.refresh(sim, 0.1)
	assert_eq(view.popup_text(0), tr("weapon.laser"))
	assert_gte(view.popup_font_size(0), 24)
	assert_almost_eq(view.popup_alpha(0), 1.0, 1e-6)
	view.refresh(sim, 0.9)
	assert_between(view.popup_alpha(0), 0.01, 0.9, "solma")
	view.refresh(sim, 0.3)
	assert_eq(view.popup_text(0), "", "1.2 sn sonra yok")


func test_the_name_stays_clear_of_bullets() -> void:
	var pair := _view()
	var view: ArsenalView = pair[0]
	var sim: Simulation = pair[1]
	# Tankın üstü mermi dolu.
	for i in 4:
		sim.bullets.spawn(3.2 + 0.2 * i, 1.9, 0.0, 0.0, 0)
	_take(view, sim, Weapon.Kind.DRILL)
	view.refresh(sim, 0.05)
	assert_false(view.popup_area(0).grow(0.1).has_point(Vector2(3.4, 1.9)))
