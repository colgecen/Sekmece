extends Node
## Bir maçı kare kare çizer (README videosu): açık tema, İngilizce, 1280x720, 30 fps.
## godot --audio-driver Dummy --path . tools/game_video.tscn -- <kare klasörü> <olay.json>
##   <saniye> <insan> <bot> <kural seti> <tohum> <harita> <ısınma saniyesi>
## Botlar "zor" oynar. Olay dosyası, oyunun çaldığı sesleri (ad + sn) taşır; ses sonradan
## oyunun kendi efekt dosyalarından mikslenir.

const SIZE := Vector2i(1280, 720)
const FPS := 30
const FRAME := 1.0 / 60.0
## Sfx ile aynı aralıklar: sesler üst üste binmesin.
const GAPS := {"fire": 0.04, "bounce": 0.05, "explosion": 0.08, "pickup": 0.0, "laser": 0.0}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0]
	var events_path := args[1]
	var seconds := args[2].to_float()
	var humans := args[3].to_int()
	var bots := args[4].to_int()
	var preset := args[5]
	var seed_value := args[6].to_int()
	var size := args[7]
	var warmup := args[8].to_float()
	DirAccess.make_dir_recursive_absolute(folder)
	TranslationServer.set_locale("en")
	Tokens.apply(true)
	var target := SubViewport.new()
	target.size = SIZE
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(target)
	var game: GameRoot = load("res://src/game/main.tscn").instantiate()
	game.settings_path = ""
	var settings := Settings.new()
	settings.language = "en"
	game.settings = settings
	game.match_config = _match(humans, bots, preset, size)
	game.random_seed = seed_value
	target.add_child(game)
	game.set_process(false)
	# Pencere odağı yokken oyun kendini duraklatır; kayıt sırasında duraklamasın.
	game.set_meta("capture", true)
	var sounds: Array = []
	var clock := 0.0
	var last := {}
	# Tur otursun: ilk saniyeler görüntüye girmez (ses de sayılmaz).
	for tick in roundi(warmup * 120.0):
		game.paused = false
		game.advance(FRAME)
	var total := roundi(seconds * FPS)
	var shot := 0
	for frame in total * 2:
		game.paused = false
		game.advance(FRAME)
		clock += FRAME
		_collect(game.sim.events, clock, sounds, last)
		if frame % 2 != 0:
			continue
		await get_tree().process_frame
		target.get_texture().get_image().save_png("%s/%04d.png" % [folder, shot])
		shot += 1
	var file := FileAccess.open(events_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(sounds))
	file.close()
	print("kare=%d tur=%d ses=%d" % [shot, game.round_number, sounds.size()])
	get_tree().quit(0)


## Oyunun ses kuralı: karede ses başına tek olay, aralık dolunca çalınır.
func _collect(events: EventQueue, clock: float, sounds: Array, last: Dictionary) -> void:
	var pending := {}
	for e in events.count:
		match events.type[e]:
			EventQueue.Type.FIRE:
				pending["fire"] = true
			EventQueue.Type.BOUNCE:
				pending["bounce"] = true
			EventQueue.Type.DEATH, EventQueue.Type.EXPLOSION:
				pending["explosion"] = true
			EventQueue.Type.PICKUP:
				pending["pickup"] = true
			EventQueue.Type.LASER:
				pending["laser"] = true
	for sound: String in pending:
		if clock - float(last.get(sound, -INF)) < GAPS[sound]:
			continue
		last[sound] = clock
		sounds.append({"at": clock, "sound": sound})


func _match(humans: int, bots: int, preset: String, size: String) -> MatchConfig:
	var setup := MatchConfig.defaults(Config.load_default())
	setup.humans = humans
	setup.bots = bots
	setup.preset = preset
	setup.size = size
	setup.difficulty = "hard"
	setup.target = 20
	return setup
