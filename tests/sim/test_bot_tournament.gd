extends BotTestBase
## T-075: bot turnuvası (BOTS §4): çökme yok, zorluklar sıralı, kimse takılı kalmaz.
##
## `full` kapısında küçük örnek; `scripts/verify.sh fuzz` (SIM_FULL=1) 1000 turu koşar.
## Her şey tohumludur: sonuç değişmez.

const QUICK_PER_PAIRING: int = 40
## Tam koşuda eşleşme başına tur; üç eşleşme + kalabalık turlar = 1000.
const FULL_PER_PAIRING: int = 300
const FULL_MELEES: int = 100
const QUICK_MELEES: int = 6
const ROUND_LIMIT: int = 120 * 90
## Gaz verip bu yarıçaptan çıkamayan bot, bu kadar tick sonra "takılı"dır (5 sn).
const STUCK_RADIUS: float = 0.2
const STUCK_TICKS: int = 600

var _stuck: Array[String] = []
var _own := {}
var _seats := {}
var _ticks: int = 0
var _rounds: int = 0


func _full() -> bool:
	return OS.get_environment("SIM_FULL") == "1"


## Bir tur oynar; kazananın zorluğunu döner ("" = berabere).
func _round(number: int, levels: Array, size: Vector2i) -> String:
	var sim := _duel(size, number, levels.size(), true)
	var seats: Array = []
	for i in levels.size():
		seats.append(i)
	var squad := _squad(sim, seats, levels, number)
	var frames := _frames(sim)
	var anchor: Array[Vector2] = []
	var pushing := PackedInt32Array()
	pushing.resize(levels.size())
	for tank in sim.tanks:
		anchor.append(Vector2(tank.x, tank.y))
	var deaths := 0
	for tick in ROUND_LIMIT:
		squad.update(sim, frames)
		sim.step(frames)
		_ticks += 1
		for e in sim.events.count:
			if sim.events.type[e] == EventQueue.Type.DEATH:
				deaths += 1
				if sim.events.a[e] == sim.events.b[e]:
					var level: String = levels[sim.events.a[e]]
					_own[level] = _own.get(level, 0) + 1
		for i in levels.size():
			var tank := sim.tanks[i]
			var at := Vector2(tank.x, tank.y)
			if at.distance_to(anchor[i]) > STUCK_RADIUS or not tank.alive:
				anchor[i] = at
				pushing[i] = 0
			elif frames[i].thrust != 0:
				pushing[i] += 1
				if pushing[i] == STUCK_TICKS:
					_stuck.append("tur=%d bot=%d (%.2f, %.2f)" % [number, i, tank.x, tank.y])
		if sim.alive_count() < 2:
			break
	_rounds += 1
	for level: String in levels:
		_seats[level] = _seats.get(level, 0) + 1
	for i in levels.size():
		if sim.tanks[i].alive and sim.alive_count() == 1:
			return levels[i]
	return ""


## İki zorluk karşı karşıya; [güçlünün galibiyeti, zayıfın, berabere].
func _versus(strong: String, weak: String, total: int) -> Array[int]:
	var result: Array[int] = [0, 0, 0]
	for number in total:
		# Yer avantajı olmasın diye koltuklar dönüşümlü.
		var levels: Array = [strong, weak] if number % 2 == 0 else [weak, strong]
		var size := Vector2i(8, 5) if number % 4 < 2 else Vector2i(12, 7)
		var winner := _round(number, levels, size)
		result[0 if winner == strong else (1 if winner == weak else 2)] += 1
	return result


func _rate(result: Array[int]) -> float:
	return float(result[0]) / maxi(result[0] + result[1], 1)


func test_tournament_ranks_the_difficulties_and_nobody_gets_stuck() -> void:
	var total := FULL_PER_PAIRING if _full() else QUICK_PER_PAIRING
	var hard_easy := _versus("hard", "easy", total)
	var normal_easy := _versus("normal", "easy", total)
	var hard_normal := _versus("hard", "normal", total)
	for number in FULL_MELEES if _full() else QUICK_MELEES:
		_round(
			number,
			["hard", "hard", "normal", "normal", "easy", "easy", "hard", "easy"],
			Vector2i(18, 10)
		)
	var seconds := _ticks / 120.0 / maxi(_rounds, 1)
	gut.p("TURNUVA tur=%d ort.süre=%.1f sn" % [_rounds, seconds])
	gut.p("TURNUVA zor-kolay=%s (%.0f%%)" % [hard_easy, _rate(hard_easy) * 100.0])
	gut.p("TURNUVA normal-kolay=%s (%.0f%%)" % [normal_easy, _rate(normal_easy) * 100.0])
	gut.p("TURNUVA zor-normal=%s (%.0f%%)" % [hard_normal, _rate(hard_normal) * 100.0])
	gut.p("TURNUVA kendi mermisi/silahı=%s koltuk=%s" % [_own, _seats])
	gut.p("TURNUVA takılan=%d %s" % [_stuck.size(), _stuck.slice(0, 5)])
	assert_gte(_rate(hard_easy), 0.70)
	assert_gte(_rate(normal_easy), 0.55)
	assert_eq(_stuck.size(), 0)
	assert_lt(seconds, 40.0)
