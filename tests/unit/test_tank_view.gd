extends GutTest
## T-034: tank görünümü (TANKS §1-§4): ölçüler, renk, ara değerleme ve animasyonlar.


func _view(color_index: int = 7) -> TankView:
	var view := TankView.new()
	view.setup(TankPalette.COLORS[color_index], Config.load_default())
	add_child_autofree(view)
	return view


func _tank(x: float, y: float, angle: float = 0.0) -> TankState:
	var tank := TankState.new()
	tank.place(x, y, angle)
	return tank


## Düğüm altındaki tüm çokgen köşelerinin `root` çerçevesindeki sınır kutusu.
func _bounds(root: Node2D, node: Node, box: Rect2) -> Rect2:
	for child in node.get_children():
		var polygon := child as Polygon2D
		if polygon != null and polygon.visible:
			for point in polygon.polygon:
				var local: Vector2 = root.to_local(polygon.to_global(point))
				box = box.expand(local) if box.has_area() else Rect2(local, Vector2.ONE * 1e-6)
		box = _bounds(root, child, box)
	return box


func test_palette_has_twelve_spec_colors_and_default_order() -> void:
	assert_eq(TankPalette.COLORS.size(), 12)
	assert_eq(TankPalette.default_for(0), Color("#3B82F6"), "P1 mavi")
	assert_eq(TankPalette.default_for(1), Color("#E5484D"), "P2 kırmızı")
	assert_eq(TankPalette.default_for(2), Color("#009E73"), "P3 yeşil")
	assert_eq(TankPalette.default_for(3), Color("#F0E442"), "P4 sarı")
	var used := {}
	for i in 8:
		used[TankPalette.default_for(i)] = true
	assert_eq(used.size(), 8, "8 tankın rengi farklı")


func test_hull_drawing_matches_the_collision_box() -> void:
	var view := _view()
	var box := _bounds(view, view.hull, Rect2())
	assert_almost_eq(box.position.x, -0.20, 1e-3)
	assert_almost_eq(box.end.x, 0.20, 1e-3)
	assert_almost_eq(box.position.y, -0.14, 1e-3)
	assert_almost_eq(box.end.y, 0.14, 1e-3)


func test_barrel_ends_at_the_muzzle() -> void:
	var view := _view()
	var box := _bounds(view, view.turret, Rect2())
	var muzzle := Config.load_default().get_float("bullet.muzzle_offset")
	assert_almost_eq(box.end.x, muzzle, 1e-3, "mermi doğuş noktası namlu ucu")


func test_pose_is_interpolated_and_turret_is_independent() -> void:
	var view := _view()
	var tank := _tank(1.0, 1.0, 0.0)
	tank.x = 2.0
	tank.angle = 0.2
	tank.turret_angle = 1.2
	tank.prev_turret_angle = 1.2
	view.refresh(tank, 0.5, 1.0)
	assert_almost_eq(view.position.x, 1.5, 1e-6)
	assert_almost_eq(view.hull.rotation, 0.1, 1e-6)
	assert_almost_eq(view.turret.rotation, 1.2, 1e-6)


func test_recoil_goes_back_three_hundredths_and_returns() -> void:
	var view := _view()
	var tank := _tank(1.0, 1.0)
	view.refresh(tank, 1.0, 1.0)
	view.fire()
	view.refresh(tank, 1.0, 0.08)
	assert_almost_eq(view.recoil(), 0.03, 1e-6, "0.08 sn'de en geride")
	view.refresh(tank, 1.0, 0.12)
	assert_almost_eq(view.recoil(), 0.0, 1e-6, "0.12 sn'de geri döner")


func test_muzzle_flash_lasts_a_couple_of_frames() -> void:
	var view := _view()
	var tank := _tank(1.0, 1.0)
	view.fire()
	view.refresh(tank, 1.0, 1.0 / 60.0)
	assert_true(view.flash.visible)
	view.refresh(tank, 1.0, 1.0 / 20.0)
	assert_false(view.flash.visible)


func test_spawn_scales_up_in_a_quarter_second() -> void:
	var view := _view()
	var tank := _tank(1.0, 1.0)
	view.spawn(false)
	view.refresh(tank, 1.0, 0.0)
	assert_almost_eq(view.scale.x, 0.6, 1e-6)
	view.refresh(tank, 1.0, 0.25)
	assert_almost_eq(view.scale.x, 1.0, 1e-6)


func test_local_marker_shows_for_its_configured_time() -> void:
	var view := _view()
	var tank := _tank(1.0, 1.0)
	view.spawn(true)
	view.refresh(tank, 1.0, 0.7)
	assert_true(view.marker.visible)
	view.refresh(tank, 1.0, 0.2)
	assert_false(view.marker.visible)


func test_dead_tank_is_hidden_and_shield_is_off_by_default() -> void:
	var view := _view()
	var tank := _tank(1.0, 1.0)
	assert_false(view.shield.visible)
	tank.alive = false
	view.refresh(tank, 1.0, 0.1)
	assert_false(view.visible)


func test_updating_creates_no_new_nodes() -> void:
	var view := _view()
	var tank := _tank(1.0, 1.0)
	var count := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for frame in 100:
		tank.x += 0.01
		if frame % 30 == 0:
			view.fire()
		view.refresh(tank, 0.5, 1.0 / 60.0)
	assert_eq(Performance.get_monitor(Performance.OBJECT_NODE_COUNT), count)
