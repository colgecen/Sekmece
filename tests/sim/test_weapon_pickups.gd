extends WeaponTestBase
## T-060: silah kutuları (WEAPONS §1): doğuş mesafeleri, sınır, ömür, alma, determinizm.

const KINDS: Array[int] = [
	Weapon.Kind.LASER, Weapon.Kind.FRAG, Weapon.Kind.GATLING, Weapon.Kind.HOMING
]


func _game(seed_value: int, size: Vector2i = Vector2i(12, 7)) -> Simulation:
	var sim := Simulation.new(_config(), _map(size, seed_value), seed_value)
	sim.pickups.kinds = PackedInt32Array(KINDS)
	Spawner.place_tanks(sim, 2, _config())
	return sim


func _distance(ax: float, ay: float, bx: float, by: float) -> float:
	return sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by))


func test_crates_appear_on_cell_centres_away_from_tanks_and_each_other() -> void:
	var failures: Array[String] = []
	var spawned := 0
	for seed_value in 60:
		var sim := _game(seed_value)
		var frames := _frames(sim)
		for tick in 4800:
			sim.step(frames)
			assert(sim.pickups.count <= 2)
			for e in sim.events.count:
				if sim.events.type[e] != EventQueue.Type.PICKUP_SPAWN:
					continue
				spawned += 1
				var x := sim.events.x[e]
				var y := sim.events.y[e]
				if fmod(x, 1.0) != 0.5 or fmod(y, 1.0) != 0.5:
					failures.append("seed=%d merkez değil" % seed_value)
				for tank in sim.tanks:
					if _distance(x, y, tank.x, tank.y) < 2.0:
						failures.append("seed=%d tanka yakın" % seed_value)
				for i in sim.pickups.count:
					var other := _distance(x, y, sim.pickups.x[i], sim.pickups.y[i])
					if other > 0.0 and other < 3.0:
						failures.append("seed=%d kutuya yakın" % seed_value)
		assert_lte(sim.pickups.count, 2)
	gut.p("doğan kutu=%d" % spawned)
	assert_gt(spawned, 150)
	assert_eq(failures.size(), 0, "%s" % [failures.slice(0, 5)])


func test_spawn_interval_is_eight_plus_minus_three_seconds() -> void:
	var gaps: Array[int] = []
	for seed_value in 200:
		var sim := _game(seed_value)
		var frames := _frames(sim)
		for tick in 1400:
			sim.step(frames)
			if _count_events(sim, EventQueue.Type.PICKUP_SPAWN) > 0:
				gaps.append(sim.tick)
				break
	assert_eq(gaps.size(), 200, "ilk kutu en geç 11 sn'de")
	assert_gte(gaps.min(), 600, "en erken 5 sn")
	assert_lte(gaps.max(), 1320, "en geç 11 sn")
	var total := 0
	for gap in gaps:
		total += gap
	assert_almost_eq(float(total) / gaps.size() / 120.0, 8.0, 0.5, "ortalama 8 sn")


func test_frequency_scales_the_interval() -> void:
	var often := _game(1)
	often.pickups.interval_scale = 0.6
	var frames := _frames(often)
	var first := -1
	for tick in 1400:
		often.step(frames)
		if first < 0 and often.pickups.count > 0:
			first = often.tick
	assert_between(first, 360, 792, "sık: 0.6 x (5..11 sn)")


func test_crate_vanishes_after_twenty_seconds() -> void:
	var sim := _arena()
	sim.add_tank(1.0, 1.0, 0.0)
	sim.pickups.place(10.5, 10.5)
	var frames := _frames(sim)
	_run(sim, frames, 2400)
	assert_eq(sim.pickups.count, 1, "20 sn dolmadan durur")
	_run(sim, frames, 1)
	assert_eq(sim.pickups.count, 0)


func test_touching_the_hull_collects_a_weapon() -> void:
	var sim := _arena()
	sim.add_tank(5.0, 5.5, 0.0)
	sim.pickups.kinds = PackedInt32Array([Weapon.Kind.LASER])
	sim.pickups.place(6.5, 5.5)
	var frames := _frames(sim)
	frames[0].thrust = 1
	var taken_at := -1.0
	for tick in 240:
		sim.step(frames)
		if _count_events(sim, EventQueue.Type.PICKUP) > 0:
			taken_at = sim.tanks[0].x
			break
	# Gövde ucu (x + 0.2) kutu dairesine (6.5 - 0.18) değdiği anda: x ~ 6.12.
	assert_almost_eq(taken_at, 6.12, 0.02)
	assert_eq(sim.tanks[0].weapon, Weapon.Kind.LASER)
	assert_eq(sim.pickups.count, 0)


func test_new_crate_replaces_the_weapon_and_never_repeats_in_a_row() -> void:
	var sim := _arena()
	sim.add_tank(5.5, 5.5, 0.0)
	sim.pickups.kinds = PackedInt32Array(KINDS)
	var frames := _frames(sim)
	var previous := Weapon.Kind.NONE
	var seen := {}
	for i in 200:
		sim.pickups.place(5.5, 5.5)
		sim.step(frames)
		var got := sim.tanks[0].weapon
		assert_ne(got, previous, "i=%d ardışık aynı silah" % i)
		previous = got
		seen[got] = seen.get(got, 0) + 1
	assert_eq(seen.size(), KINDS.size())
	for kind: int in seen:
		assert_between(seen[kind], 30, 70, "yaklaşık eşit olasılık: %d" % kind)


func test_dead_tank_cannot_collect() -> void:
	var sim := _arena()
	sim.add_tank(5.5, 5.5, 0.0)
	sim.tanks[0].alive = false
	sim.pickups.kinds = PackedInt32Array(KINDS)
	sim.pickups.place(5.5, 5.5)
	sim.step(_frames(sim))
	assert_eq(sim.pickups.count, 1)


func test_no_weapons_means_no_crates() -> void:
	var sim := _arena()
	sim.add_tank(1.0, 1.0, 0.0)
	_run(sim, _frames(sim), 3000)
	assert_eq(sim.pickups.count, 0)


func test_crates_are_part_of_the_deterministic_state() -> void:
	var a := _game(9)
	var b := _game(9)
	for tick in 2000:
		a.step(_frames(a))
		b.step(_frames(b))
	assert_gt(a.pickups.count, 0)
	assert_eq(a.state_hash(), b.state_hash())
	b.pickups.x[0] += 1.0
	assert_ne(a.state_hash(), b.state_hash(), "kutu konumu özete girer")
