extends GutTest
## Silah görünümleri: kutu ve alınan silahın adı (WEAPONS §1).


func _config() -> Config:
	return Config.load_default()


func _sim() -> Simulation:
	var maze := Maze.from_seed(Vector2i(8, 5), 1, PackedFloat64Array([0.2, 0.3]))
	var sim := Simulation.new(_config(), MazeWalls.build(maze, 0.07), 1)
	sim.add_tank(1.5, 1.5, 0.0)
	return sim


func _board(sim: Simulation) -> BoardView:
	var board: BoardView = add_child_autofree(BoardView.new())
	board.setup_round(sim, _config())
	return board


func test_pickup_shows_the_weapon_name_near_the_tank_for_a_moment() -> void:
	var sim := _sim()
	var board := _board(sim)
	sim.pickups.kinds = PackedInt32Array([Weapon.Kind.LASER])
	sim.pickups.place(1.5, 1.5)
	sim.step([InputFrame.new()] as Array[InputFrame])
	board.on_events(sim)
	board.refresh(sim, 1.0, 0.0)
	assert_eq(board.arsenal.popup_text(0), tr("weapon.laser"))
	board.refresh(sim, 1.0, 0.9)
	assert_ne(board.arsenal.popup_text(0), "", "1 sn dolmadan")
	board.refresh(sim, 1.0, 0.4)
	assert_eq(board.arsenal.popup_text(0), "", "1.2 sn sonra")


func test_crates_follow_the_simulation() -> void:
	var sim := _sim()
	var board := _board(sim)
	sim.pickups.place(3.5, 3.5)
	sim.pickups.place(6.5, 1.5)
	board.refresh(sim, 1.0, 0.0)
	assert_eq(board.arsenal.crate_count(), 2)
	sim.pickups.count = 0
	board.refresh(sim, 1.0, 0.0)
	assert_eq(board.arsenal.crate_count(), 0)


func test_laser_aim_is_previewed_while_held_and_beam_drawn_after() -> void:
	var sim := _sim()
	var board := _board(sim)
	sim.give_weapon(0, Weapon.Kind.LASER)
	var input := InputFrame.new()
	input.fire = true
	input.fire_pressed = true
	sim.step([input] as Array[InputFrame])
	board.refresh(sim, 1.0, 0.0)
	assert_eq(board.arsenal.preview_points(0).size(), 10)
	assert_eq(board.arsenal.beam_points(0).size(), 0)
	input.fire = false
	input.fire_pressed = false
	sim.step([input] as Array[InputFrame])
	board.refresh(sim, 1.0, 0.0)
	assert_eq(board.arsenal.preview_points(0).size(), 0)
	assert_eq(board.arsenal.beam_points(0).size(), 10)


func test_bomb_is_drawn_while_flying_and_explosion_puffs() -> void:
	var sim := _sim()
	var board := _board(sim)
	sim.give_weapon(0, Weapon.Kind.FRAG)
	var input := InputFrame.new()
	input.fire_pressed = true
	sim.step([input] as Array[InputFrame])
	board.on_events(sim)
	board.refresh(sim, 1.0, 0.0)
	assert_eq(board.arsenal.special_positions().size(), 1)
	sim.step([input] as Array[InputFrame])
	board.on_events(sim)
	board.refresh(sim, 1.0, 0.0)
	assert_eq(board.arsenal.special_positions().size(), 0)
	assert_gt(board.effects.active, 1, "patlama dumanı")


func test_shield_ring_shows_blinks_and_disappears() -> void:
	var sim := _sim()
	var board := _board(sim)
	var ring := board.tank_views[0].shield
	board.refresh(sim, 1.0, 0.0)
	assert_false(ring.visible)
	sim.give_weapon(0, Weapon.Kind.SHIELD)
	board.refresh(sim, 1.0, 0.0)
	assert_true(ring.visible)
	sim.tanks[0].shield_ticks = 60
	var seen := {}
	for frame in 20:
		board.refresh(sim, 1.0, 0.03)
		seen[ring.visible] = true
	assert_eq(seen.size(), 2, "son saniyede yanıp söner")
	sim.tanks[0].shield_ticks = 0
	board.refresh(sim, 1.0, 0.0)
	assert_false(ring.visible)


func test_weapon_effects_are_drawn_above_the_tanks_and_crates_below() -> void:
	var sim := _sim()
	var board := _board(sim)
	var overlay := board.arsenal.overlay
	assert_gt(overlay.z_index, board.tank_views[0].z_index)
	assert_eq(board.arsenal.z_index, 0)
	assert_lt(board.arsenal.get_index(), board.tank_views[0].get_index())
