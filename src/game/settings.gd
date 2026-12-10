class_name Settings
extends RefCounted
## Kullanıcı ayarları ve user://settings.json (ARCHITECTURE §4, SPEC §15).
##
## Yazma atomiktir (.tmp, sonra yeniden adlandırma). Oyun hiçbir dosya yüzünden açılamaz
## duruma düşmez: bozuk dosya .bak olarak saklanır; tek bir bozuk değer yalnız o değeri
## varsayılana döndürür ve dosyanın aslı yine yedeklenir.

const VERSION: int = 2
const DEFAULT_PATH: String = "user://settings.json"
const PLAYERS: int = 4
const MIN_UI_SCALE: float = 0.9
const MAX_UI_SCALE: float = 1.5
const LANGUAGES: PackedStringArray = ["auto", "tr", "en"]
const MODE_NAMES: PackedStringArray = ["classic", "direction", "mouse"]

var language: String = "auto"
var master_volume: float = 1.0
var sfx_volume: float = 1.0
var fullscreen: bool = false
var vsync: bool = true
var light_theme: bool = false
## Arayüz ölçeği (UI §7).
var ui_scale: float = 1.0
var screen_shake: bool = true
var slow_motion: bool = true
var track_trails: bool = true
var tank_numbers: bool = false
## Renkten bağımsız desen işareti (renk körlüğü).
var tank_patterns: bool = false
var high_contrast: bool = false
var bounce_sparks: bool = true
var players: Array[PlayerControls] = []
## Maç ayarları ekranının hatırladıkları (T-055).
var last_match: Dictionary = {}
## "Özel" kural setinin değerleri (MatchRules); boşsa varsayılanlar.
var match_rules: Dictionary = {}
## Yükleme sırasında bir şey okunamayıp varsayılana dönüldü mü.
var recovered: bool = false


func _init() -> void:
	for i in PLAYERS:
		players.append(PlayerControls.defaults(i))
		players[i].mode = default_mode(i)


## 1. oyuncu hiç ayar yapmadan WASD + fare ile oynar; diğerleri klavyede klasiktir.
static func default_mode(player_index: int) -> PlayerControls.Mode:
	return PlayerControls.Mode.MOUSE if player_index == 0 else PlayerControls.Mode.CLASSIC


static func load_from(path: String) -> Settings:
	var source := JsonFile.source(path)
	if source.is_empty():
		return Settings.new()
	var data: Variant = JsonFile.parse(source)
	var version := _version_of(data)
	if version < 0 or version > VERSION:
		DirAccess.rename_absolute(source, path + ".bak")
		var fresh := Settings.new()
		fresh.recovered = true
		return fresh
	var settings := from_dict(_migrate(data, version))
	if settings.recovered:
		DirAccess.copy_absolute(source, path + ".bak")
	return settings


func save_to(path: String) -> Error:
	return JsonFile.write(path, to_dict())


func to_dict() -> Dictionary:
	var list: Array = []
	for controls in players:
		list.append(_player_to_dict(controls))
	return {
		"version": VERSION,
		"language": language,
		"audio": {"master": master_volume, "sfx": sfx_volume},
		"video":
		{
			"fullscreen": fullscreen,
			"vsync": vsync,
			"light_theme": light_theme,
			"ui_scale": ui_scale,
			"screen_shake": screen_shake,
			"slow_motion": slow_motion,
			"track_trails": track_trails,
		},
		"accessibility":
		{
			"tank_numbers": tank_numbers,
			"tank_patterns": tank_patterns,
			"high_contrast": high_contrast,
			"bounce_sparks": bounce_sparks,
		},
		"controls": {"players": list},
		"last_match": last_match.duplicate(true),
		"match_rules": match_rules.duplicate(true),
	}


## Eksik alanlar varsayılandır; yanlış türde alan varsayılana döner ve `recovered` olur.
static func from_dict(data: Dictionary) -> Settings:
	var s := Settings.new()
	var chosen: String = s._read(data, "language", s.language)
	if LANGUAGES.has(chosen):
		s.language = chosen
	else:
		s.recovered = true
	var audio: Dictionary = s._read(data, "audio", {})
	s.master_volume = clampf(s._read(audio, "master", 1.0), 0.0, 1.0)
	s.sfx_volume = clampf(s._read(audio, "sfx", 1.0), 0.0, 1.0)
	var video: Dictionary = s._read(data, "video", {})
	s.fullscreen = s._read(video, "fullscreen", s.fullscreen)
	s.vsync = s._read(video, "vsync", s.vsync)
	s.light_theme = s._read(video, "light_theme", s.light_theme)
	s.ui_scale = clampf(s._read(video, "ui_scale", 1.0), MIN_UI_SCALE, MAX_UI_SCALE)
	s.screen_shake = s._read(video, "screen_shake", s.screen_shake)
	s.slow_motion = s._read(video, "slow_motion", s.slow_motion)
	s.track_trails = s._read(video, "track_trails", s.track_trails)
	var access: Dictionary = s._read(data, "accessibility", {})
	s.tank_numbers = s._read(access, "tank_numbers", s.tank_numbers)
	s.tank_patterns = s._read(access, "tank_patterns", s.tank_patterns)
	s.high_contrast = s._read(access, "high_contrast", s.high_contrast)
	s.bounce_sparks = s._read(access, "bounce_sparks", s.bounce_sparks)
	var controls: Dictionary = s._read(data, "controls", {})
	var list: Array = s._read(controls, "players", [])
	for i in mini(list.size(), PLAYERS):
		if list[i] is Dictionary:
			s._read_player(list[i], s.players[i])
		else:
			s.recovered = true
	s.last_match = _whole_numbers(s._read(data, "last_match", {}))
	s.match_rules = _whole_numbers(s._read(data, "match_rules", {}))
	return s


## `fallback` ile aynı türdeyse değeri, değilse `fallback`'i döner.
func _read(data: Dictionary, key: String, fallback: Variant) -> Variant:
	if not data.has(key):
		return fallback
	var value: Variant = data[key]
	var number := typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT
	if typeof(value) == typeof(fallback) or (typeof(fallback) == TYPE_FLOAT and number):
		return value
	recovered = true
	return fallback


func _read_player(data: Dictionary, controls: PlayerControls) -> void:
	var mode := MODE_NAMES.find(_read(data, "mode", MODE_NAMES[controls.mode]))
	if mode >= 0:
		controls.mode = mode as PlayerControls.Mode
	else:
		recovered = true
	var turn: String = _read(data, "turn_style", "instant")
	controls.instant_turn = turn != "smooth"
	var movement: String = _read(data, "mouse_move", "keys")
	controls.click_to_move = movement == "click"
	if turn not in ["instant", "smooth"] or movement not in ["keys", "click"]:
		recovered = true
	_read_gamepad(data.get("gamepad", "auto"), controls)
	var bindings: Dictionary = _read(data, "bindings", {})
	for each: PlayerControls.Mode in PlayerControls.Mode.values():
		var table: Dictionary = _read(bindings, MODE_NAMES[each], {})
		for action in PlayerControls.actions(each):
			_read_slots(table, each, action, controls)


func _read_gamepad(value: Variant, controls: PlayerControls) -> void:
	if value is String and value == "auto":
		controls.gamepad = PlayerControls.PAD_AUTO
	elif value is String and value == "none":
		controls.gamepad = PlayerControls.PAD_NONE
	elif (
		(value is int or value is float)
		and float(value) == floorf(value)
		and value >= 0
		and value <= Binding.MAX_DEVICE
	):
		controls.gamepad = int(value)
	else:
		recovered = true


## Bir eylemin iki yuvası: metin ya da null. Tanınmayan atama varsayılanda kalır.
func _read_slots(
	table: Dictionary, mode: PlayerControls.Mode, action: String, controls: PlayerControls
) -> void:
	if not table.has(action):
		return
	var slots: Variant = table[action]
	if not (slots is Array) or (slots as Array).size() != PlayerControls.SLOTS:
		recovered = true
		return
	for slot in PlayerControls.SLOTS:
		var text: Variant = slots[slot]
		if text == null:
			controls.set_binding(mode, action, slot, Binding.NONE)
			continue
		var id := Binding.from_text(text) if text is String else Binding.NONE
		if id == Binding.NONE:
			recovered = true
		else:
			controls.set_binding(mode, action, slot, id)


static func _player_to_dict(controls: PlayerControls) -> Dictionary:
	var bindings := {}
	for each: PlayerControls.Mode in PlayerControls.Mode.values():
		var table := {}
		for action in PlayerControls.actions(each):
			var slots: Array = []
			for slot in PlayerControls.SLOTS:
				var text := Binding.to_text(controls.get_binding(each, action, slot))
				slots.append(null if text.is_empty() else text)
			table[action] = slots
		bindings[MODE_NAMES[each]] = table
	var gamepad: Variant = controls.gamepad
	if controls.gamepad == PlayerControls.PAD_AUTO:
		gamepad = "auto"
	elif controls.gamepad == PlayerControls.PAD_NONE:
		gamepad = "none"
	return {
		"mode": MODE_NAMES[controls.mode],
		"turn_style": "instant" if controls.instant_turn else "smooth",
		"mouse_move": "click" if controls.click_to_move else "keys",
		"gamepad": gamepad,
		"bindings": bindings,
	}


## Sürümsüz dosya 0 sayılır; okunamayan sürümde -1.
static func _version_of(data: Variant) -> int:
	if not (data is Dictionary):
		return -1
	var version: Variant = (data as Dictionary).get("version", 0)
	if not (version is int or version is float) or version < 0:
		return -1
	return int(version)


## Eski biçimleri sırayla güncel sürüme taşır. 0 -> 1: yalnız sürüm alanı eklenir.
## 1 -> 2: kontrollerine hiç dokunmamış 1. oyuncu yeni varsayılana (fare) geçer.
static func _migrate(data: Dictionary, version: int) -> Dictionary:
	var result := data.duplicate(true)
	if version < 1:
		result["version"] = 1
	if version < 2:
		_adopt_mouse_default(result)
		result["version"] = 2
	return result


## Klasik mod ve klasik tuşlar hâlâ ilk haliyse oyuncu seçim yapmamıştır.
static func _adopt_mouse_default(data: Dictionary) -> void:
	var controls: Variant = data.get("controls")
	var players_list: Variant = controls.get("players") if controls is Dictionary else null
	if not (players_list is Array) or (players_list as Array).is_empty():
		return
	var first: Variant = players_list[0]
	if not (first is Dictionary) or str(first.get("mode", "classic")) != "classic":
		return
	var bindings: Variant = first.get("bindings", {})
	var untouched: Dictionary = _player_to_dict(PlayerControls.defaults(0)).bindings.classic
	if bindings is Dictionary and bindings.get("classic", untouched) == untouched:
		first["mode"] = "mouse"


## JSON tüm sayıları float okur; tam olanları int'e döndürür (gidiş-dönüş eşitliği).
static func _whole_numbers(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Dictionary:
		var table := {}
		for key: Variant in value:
			table[key] = _whole_numbers(value[key])
		return table
	if value is Array:
		return (value as Array).map(_whole_numbers)
	return value
