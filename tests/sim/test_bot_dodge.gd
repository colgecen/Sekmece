extends BotTestBase
## T-073: mermi tahmini ve kaçınma (BOTS §2.1-2.2).


## Bota doğru uçan tek mermiyle 100 deneme; hayatta kalma sayısı.
func _survivals(difficulty: String) -> int:
	var rng := Pcg32.new(73)
	var survived := 0
	for case in 100:
		var sim := _arena(Vector2i(10, 10))
		sim.add_tank(5.0, 5.0, rng.next_float() * TAU)
		# Rakipsiz bot: yalnız kaçınır.
		var squad := _squad(sim, [0], [difficulty], case)
		var from := rng.next_float() * TAU
		var distance := 2.5 + rng.next_float() * 1.5
		var jitter := (rng.next_float() - 0.5) * 0.1
		var x := 5.0 + cos(from) * distance
		var y := 5.0 + sin(from) * distance
		var heading := atan2(5.0 - y, 5.0 - x) + jitter / distance
		sim.bullets.spawn(x, y, cos(heading) * 3.5, sin(heading) * 3.5, 1)
		_play(sim, squad, _frames(sim), 180, func() -> bool: return not sim.tanks[0].alive)
		if sim.tanks[0].alive:
			survived += 1
	return survived


func test_hard_bot_dodges_what_a_still_tank_cannot() -> void:
	var hard := _survivals("hard")
	var normal := _survivals("normal")
	var easy := _survivals("easy")
	gut.p("hayatta kalma (100 atış): zor=%d normal=%d kolay=%d" % [hard, normal, easy])
	# Tek nişanlı mermi: Zor neredeyse hep kaçar, Normal çoğu kez vurulabilir, Kolay çoğu kez vurulur.
	assert_gte(hard, 90)
	assert_between(normal, 40, 80)
	assert_between(easy, 8, 50)
	assert_lt(easy, normal)
	assert_lt(normal, hard)


func test_forecast_follows_the_real_bullet_through_bounces() -> void:
	var rng := Pcg32.new(3)
	var worst := 0.0
	for case in 50:
		var sim := _duel(Vector2i(8, 5), case)
		var angle := rng.next_float() * TAU
		sim.tanks[0].alive = false
		sim.tanks[1].alive = false
		sim.bullets.spawn(3.5, 2.5, cos(angle) * 3.5, sin(angle) * 3.5, 0)
		var forecast := BulletForecast.new(_config(), sim.walls)
		var slot := forecast.slot_for(sim, 0, 1.5)
		var predicted: Array[Vector2] = []
		for sample in 12:
			forecast.sample(slot, (sample + 1) * 12 / 120.0)
			predicted.append(Vector2(forecast.x, forecast.y))
		var frames := _frames(sim)
		for sample in 12:
			_run(sim, frames, 12)
			var real := Vector2(sim.bullets.x[0], sim.bullets.y[0])
			worst = maxf(worst, real.distance_to(predicted[sample]))
	gut.p("tahmin hatası en çok %s" % worst)
	assert_lt(worst, 1e-4)


func test_bot_steps_out_of_its_own_returning_bullet() -> void:
	var survived := 0
	for case in 20:
		var sim := _arena(Vector2i(4, 3))
		sim.add_tank(1.0, 1.5, 0.0)
		var squad := _squad(sim, [0], ["hard"], case)
		var frames := _frames(sim)
		# Elle ateş: mermi karşı duvardan dönüp geri gelir.
		_pull(frames, 0)
		sim.step(frames)
		_play(sim, squad, frames, 240, func() -> bool: return not sim.tanks[0].alive)
		if sim.tanks[0].alive:
			survived += 1
	assert_gte(survived, 19)


func test_hard_bots_rarely_die_by_their_own_bullet() -> void:
	var own := 0
	var seats := 0
	for map_seed in 60:
		var sim := _duel(Vector2i(8, 5), map_seed)
		var squad := _squad(sim, [0, 1], ["hard", "hard"], map_seed)
		var frames := _frames(sim)
		for tick in 120 * 40:
			squad.update(sim, frames)
			sim.step(frames)
			for e in sim.events.count:
				if (
					sim.events.type[e] == EventQueue.Type.DEATH
					and sim.events.a[e] == sim.events.b[e]
				):
					own += 1
			if sim.alive_count() < 2:
				break
		seats += 2
	gut.p("kendi mermisiyle ölüm: %d / %d" % [own, seats])
	assert_lte(own, seats * 2 / 100)


func test_forecast_stays_right_for_a_bullet_that_has_bounced_for_seconds() -> void:
	var rng := Pcg32.new(8)
	var worst := 0.0
	var most_bounces := 0
	for case in 30:
		var sim := _duel(Vector2i(6, 4), case)
		sim.tanks[0].alive = false
		sim.tanks[1].alive = false
		var angle := rng.next_float() * TAU
		sim.bullets.spawn(2.5, 1.5, cos(angle) * 3.5, sin(angle) * 3.5, 0)
		var forecast := BulletForecast.new(_config(), sim.walls)
		var frames := _frames(sim)
		var bounces := 0
		var predicted := Vector2.ZERO
		# Her 0.1 sn'de sorulur (botların yaptığı gibi): 0.6 sn sonrasını bilmeli.
		for round_trip in 90:
			var slot := forecast.slot_for(sim, 0, 0.6)
			forecast.sample(slot, 0.6)
			predicted = Vector2(forecast.x, forecast.y)
			var probe := BulletTracer.new(_config(), sim.walls)
			probe.start(sim.bullets.x[0], sim.bullets.y[0], sim.bullets.vx[0], sim.bullets.vy[0])
			probe.advance_ticks(72, sim.dt)
			worst = maxf(worst, predicted.distance_to(Vector2(probe.x, probe.y)))
			for tick in 12:
				sim.step(frames)
				bounces += _count_events(sim, EventQueue.Type.BOUNCE)
		most_bounces = maxi(most_bounces, bounces)
	gut.p("en çok sekme=%d, en büyük tahmin hatası=%s" % [most_bounces, worst])
	assert_gt(most_bounces, 24)
	assert_lt(worst, 0.02)
