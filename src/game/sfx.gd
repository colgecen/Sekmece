class_name Sfx
extends Node
## Ses efektleri (tools/gen_sfx.py). Sim olayları kuyruklanır ve karede bir kez çalınır: aynı
## karedeki on sekme tek sestir, aynı ses art arda sık sık yinelenmez.

## Efektlerin veri yolu; Ana veri yoluna bağlanır.
const BUS: String = "Effects"
const FOLDER: String = "res://assets/audio/"
## Üst üste binen sesler bu düzeyi aşamaz (dB).
const CEILING_DB: float = -0.5
## Ses başına aynı anda en çok bu kadar çalan örnek.
const VOICES: int = 4
## Aynı sesin iki çalınışı arası en az süre (sn).
const GAPS: Dictionary = {
	"fire": 0.04,
	"bounce": 0.05,
	"explosion": 0.08,
	"pickup": 0.0,
	"menu": 0.03,
	"laser": 0.0,
}

## Ad -> kaç kez çalındı (testler ve tanı için).
var played: Dictionary = {}

var _voices: Dictionary = {}
var _next: Dictionary = {}
var _last: Dictionary = {}
var _pending: Dictionary = {}
var _clock: float = 0.0


func _init() -> void:
	ensure_bus()
	for sound: String in GAPS:
		var stream: AudioStream = load(FOLDER + sound + ".wav")
		var list: Array[AudioStreamPlayer] = []
		for i in VOICES:
			var voice := AudioStreamPlayer.new()
			voice.stream = stream
			voice.bus = BUS
			add_child(voice)
			list.append(voice)
		_voices[sound] = list
		_next[sound] = 0
		_last[sound] = -INF


static func ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, BUS)
	AudioServer.set_bus_send(index, "Master")
	# Patlama + atış + lazer aynı anda çalınca toplam 1.0'ı aşıp kırpılırdı.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = CEILING_DB
	AudioServer.add_bus_effect(index, limiter)


## Ayarlardaki ana ve efekt düzeyi (0..1); sıfır susturur.
static func apply_volumes(master: float, effects: float) -> void:
	ensure_bus()
	_set_volume(0, master)
	_set_volume(AudioServer.get_bus_index(BUS), effects)


static func _set_volume(bus: int, level: float) -> void:
	AudioServer.set_bus_mute(bus, level <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(level, 0.0001)))


## Bu adımın olaylarının seslerini kuyruğa alır.
func on_events(events: EventQueue) -> void:
	for e in events.count:
		match events.type[e]:
			EventQueue.Type.FIRE:
				_pending["fire"] = true
			EventQueue.Type.BOUNCE:
				_pending["bounce"] = true
			EventQueue.Type.DEATH, EventQueue.Type.EXPLOSION:
				_pending["explosion"] = true
			EventQueue.Type.PICKUP:
				_pending["pickup"] = true
			EventQueue.Type.LASER:
				_pending["laser"] = true


## Karede bir kez: bekleyen sesler (aralığı dolanlar) çalınır, kalanı unutulur.
func flush() -> void:
	for sound: String in _pending:
		play(sound)
	_pending.clear()


## Hemen çalar (menü tıkı); aralık dolmadıysa sessiz kalır.
func play(sound: String) -> void:
	if _clock - _last[sound] < GAPS[sound]:
		return
	_last[sound] = _clock
	var voices: Array[AudioStreamPlayer] = _voices[sound]
	voices[_next[sound]].play()
	_next[sound] = (_next[sound] + 1) % VOICES
	played[sound] = played.get(sound, 0) + 1


func advance(delta: float) -> void:
	_clock += delta


func _process(delta: float) -> void:
	advance(delta)
