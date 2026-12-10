extends BotTestBase
## T-074: botların silah kullanımı (BOTS §2.5).


## Silahlı bot + hareketsiz hedef, `trials` kez. [hedef ölen, bot ölen, olay sayısı]
func _trial(
	kind: int, difficulty: String, trials: int, event: int, walls: Array = []
) -> Array[int]:
	var kills := 0
	var suicides := 0
	var events := 0
	for case in trials:
		var rng := Pcg32.new(900 + case)
		var sim := _arena(Vector2i(8, 3), walls)
		sim.add_tank(0.8, 1.5, rng.next_float() * TAU)
		sim.add_tank(6.2 + rng.next_float(), 0.5 + rng.next_float() * 2.0, rng.next_float() * TAU)
		sim.give_weapon(0, kind)
		var squad := _squad(sim, [0], [difficulty], case)
		var frames := _frames(sim)
		for tick in 120 * 12:
			squad.update(sim, frames)
			sim.step(frames)
			events += _count_events(sim, event)
			if not sim.tanks[0].alive or not sim.tanks[1].alive:
				break
		kills += 0 if sim.tanks[1].alive else 1
		suicides += 0 if sim.tanks[0].alive else 1
	return [kills, suicides, events]


func test_homing_missile_is_fired_right_away() -> void:
	var sim := _arena(Vector2i(8, 3))
	sim.add_tank(1.5, 1.5, PI)
	sim.add_tank(6.5, 1.5, 0.0)
	sim.give_weapon(0, Weapon.Kind.HOMING)
	var squad := _squad(sim, [0], ["normal"])
	var ticks := _play(
		sim, squad, _frames(sim), 600, func() -> bool: return sim.specials.count_of(0) > 0
	)
	assert_lt(ticks, 120)


func test_gatling_sprays_and_wins() -> void:
	var result := _trial(Weapon.Kind.GATLING, "normal", 20, EventQueue.Type.FIRE)
	gut.p("makineli: isabet=%d kendini=%d atış=%d" % result)
	assert_gte(result[0], 18)
	assert_gt(result[2], 20 * 4, "tek tek değil seri")


func test_laser_is_aimed_then_released() -> void:
	var result := _trial(Weapon.Kind.LASER, "hard", 20, EventQueue.Type.LASER)
	gut.p("lazer: isabet=%d kendini=%d ışın=%d" % result)
	assert_gte(result[0], 18)
	assert_eq(result[1], 0, "kendini vuracaksa bırakmaz")
	assert_gte(result[2], 16)


func test_laser_banks_around_a_wall() -> void:
	var result := _trial(Weapon.Kind.LASER, "hard", 10, EventQueue.Type.LASER, [["v", 4, 1]])
	gut.p("lazer (duvar): isabet=%d kendini=%d ışın=%d" % result)
	assert_gte(result[0], 8)
	assert_eq(result[1], 0)


func test_frag_is_thrown_and_detonated() -> void:
	var result := _trial(Weapon.Kind.FRAG, "hard", 30, EventQueue.Type.EXPLOSION)
	gut.p("frag: isabet=%d kendini=%d patlama=%d" % result)
	assert_gte(result[2], 28)
	assert_gte(result[0], 20)
	assert_lte(result[1], 3)


func test_hard_bot_pilots_the_rc_missile_around_walls() -> void:
	var result := _trial(
		Weapon.Kind.RC,
		"hard",
		20,
		EventQueue.Type.EXPLOSION,
		[["v", 3, 0], ["v", 3, 1], ["v", 5, 1], ["v", 5, 2]]
	)
	gut.p("uzaktan füze: isabet=%d kendini=%d patlama=%d" % result)
	assert_gte(result[0], 17)
	assert_lte(result[1], 1)


func test_easy_bot_gets_rid_of_the_rc_missile_without_dying() -> void:
	var result := _trial(Weapon.Kind.RC, "easy", 20, EventQueue.Type.EXPLOSION)
	gut.p("uzaktan füze (kolay): isabet=%d kendini=%d" % [result[0], result[1]])
	assert_lte(result[1], 4)


func test_bots_use_every_weapon_in_full_games() -> void:
	var used := {}
	var rng := Pcg32.new(74)
	var kinds := Weapon.available()
	for map_seed in 40:
		var sim := _duel(Vector2i(8, 5), map_seed, 4, true)
		var squad := _squad(sim, [0, 1, 2, 3], ["hard", "hard", "normal", "easy"], map_seed)
		var frames := _frames(sim)
		for tick in 120 * 20:
			# Kutu şansını beklemeden silah dağıtılır.
			if tick % 240 == 0:
				for i in 4:
					if sim.tanks[i].alive and sim.tanks[i].weapon == Weapon.Kind.NONE:
						sim.give_weapon(i, kinds[rng.next_bounded(kinds.size())])
			var before := PackedInt32Array()
			for tank in sim.tanks:
				before.append(tank.weapon)
			squad.update(sim, frames)
			sim.step(frames)
			# Silah kullanıldı: o tank bu adımda (silahı elindeyken) atış ya da ışın üretti.
			for e in sim.events.count:
				var type := sim.events.type[e]
				if type == EventQueue.Type.FIRE or type == EventQueue.Type.LASER:
					var shooter := sim.events.a[e]
					if before[shooter] != Weapon.Kind.NONE:
						used[before[shooter]] = true
			if sim.alive_count() < 2:
				break
	gut.p("kullanılan silahlar=%s" % [used.keys()])
	for kind: int in kinds:
		# Kalkan ve matkap ateş tuşu kullanmaz: alınır alınmaz çalışır.
		if kind != Weapon.Kind.SHIELD and kind != Weapon.Kind.DRILL:
			assert_true(used.has(kind), "silah %d kullanılmadı" % kind)
