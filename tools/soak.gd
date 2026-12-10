extends SceneTree
## Uzun oyun testi (T-101): gerçek GameRoot ile 8 tanklı botlu maçı `minutes` dakika oynatır, her
## dakika nesne / düğüm / bellek sayılarını yazar ve büyüme eğimini hesaplar.
##   godot --headless --path . -s tools/soak.gd -- [dakika=30] [kural=chaos] [çıktı.json]
## Çıkış kodu 1: ısınmadan sonra sayılar büyüyor.

## Isınma: ilk bu kadar dakika eğime katılmaz (havuzlar, önbellekler dolsun).
const WARMUP_MINUTES: int = 3
const FRAME: float = 1.0 / 60.0
## Dakikada bu kadar yeni nesne / düğüm ya da bayt sızıntı sayılmaz (ölçüm gürültüsü).
const TOLERATED_OBJECTS_PER_MINUTE: float = 20.0
const TOLERATED_NODES_PER_MINUTE: float = 5.0
const TOLERATED_BYTES_PER_MINUTE: float = 256.0 * 1024.0


func _init() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var minutes := int(args[0]) if args.size() > 0 else 30
	var preset: String = args[1] if args.size() > 1 else "chaos"
	var report: String = args[2] if args.size() > 2 else ""
	await process_frame
	var app: App = load("res://src/ui/app.tscn").instantiate()
	app.settings_path = ""
	app.stats_path = ""
	app.settings = Settings.new()
	root.add_child(app)
	await process_frame
	var setup := MatchConfig.defaults(app.config)
	setup.humans = 1
	setup.bots = 7
	setup.preset = preset
	setup.size = "medium"
	setup.target = 1000
	setup.difficulty = "hard"
	app.start_match(setup, 1)
	var game := app.screen as GameRoot
	game.set_process(false)
	# Hep dövüşsünler: duran insan ilk turda ölür, kalanlar birbirini bulur.
	var rows: Array[Dictionary] = []
	var frame_times := PackedFloat64Array()
	var frames_per_minute := roundi(60.0 / FRAME)
	var rounds := 0
	var last_round := game.round_number
	for minute in minutes:
		var worst := 0.0
		var total := 0.0
		for frame in frames_per_minute:
			var started := Time.get_ticks_usec()
			game.advance(FRAME)
			var spent := (Time.get_ticks_usec() - started) / 1000.0
			# Gerçek oyundaki gibi her karede motora dönülür: queue_free'ler burada işlenir.
			await process_frame
			total += spent
			worst = maxf(worst, spent)
			if game.round_number != last_round:
				rounds += 1
				last_round = game.round_number
			if game.match_state.is_over():
				break
		frame_times.append(total / frames_per_minute)
		(
			rows
			. append(
				{
					"minute": minute + 1,
					"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
					"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
					"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
					"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
					"memory": Performance.get_monitor(Performance.MEMORY_STATIC),
					"frame_ms": total / frames_per_minute,
					"worst_ms": worst,
					"rounds": rounds,
				}
			)
		)
		var row: Dictionary = rows[-1]
		print(
			(
				(
					"dk %2d: nesne=%d düğüm=%d yetim=%d kaynak=%d bellek=%.1f MB "
					+ "kare=%.2f ms en kötü=%.1f ms tur=%d"
				)
				% [
					minute + 1,
					row.objects,
					row.nodes,
					row.orphans,
					row.resources,
					row.memory / 1048576.0,
					row.frame_ms,
					row.worst_ms,
					rounds,
				]
			)
		)
	var verdict := _slopes(rows)
	print(verdict.text)
	if not report.is_empty():
		var file := FileAccess.open(report, FileAccess.WRITE)
		file.store_string(
			JSON.stringify(
				{"minutes": minutes, "preset": preset, "rows": rows, "slopes": verdict}, "  "
			)
		)
	quit(0 if verdict.ok else 1)


## Isınmadan sonraki satırlara doğru en küçük kareler eğimi (birim / dakika).
func _slopes(rows: Array[Dictionary]) -> Dictionary:
	var used := rows.filter(func(row: Dictionary) -> bool: return row.minute > WARMUP_MINUTES)
	var result := {"ok": true, "text": ""}
	if used.size() < 3:
		result.text = "eğim için yeterli dakika yok (ısınma %d dk)" % WARMUP_MINUTES
		return result
	var limits := {
		"objects": TOLERATED_OBJECTS_PER_MINUTE,
		"nodes": TOLERATED_NODES_PER_MINUTE,
		"memory": TOLERATED_BYTES_PER_MINUTE,
	}
	for key: String in limits:
		var slope := _slope(used, key)
		result[key] = slope
		var fine: bool = slope <= limits[key]
		result.ok = result.ok and fine
		result.text += (
			"eğim %s: %+.2f /dk (sınır %.0f) %s\n"
			% [key, slope, limits[key], "tamam" if fine else "BÜYÜYOR"]
		)
	var frame_first := float(used[0].frame_ms)
	var frame_last := float(used[-1].frame_ms)
	result.text += "kare süresi ilk=%.2f ms son=%.2f ms" % [frame_first, frame_last]
	return result


func _slope(rows: Array, key: String) -> float:
	var count := float(rows.size())
	var sum_x := 0.0
	var sum_y := 0.0
	var sum_xy := 0.0
	var sum_xx := 0.0
	for row: Dictionary in rows:
		var x := float(row.minute)
		var y := float(row[key])
		sum_x += x
		sum_y += y
		sum_xy += x * y
		sum_xx += x * x
	return (count * sum_xy - sum_x * sum_y) / (count * sum_xx - sum_x * sum_x)
