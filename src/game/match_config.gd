class_name MatchConfig
extends RefCounted
## Bir maçın ayarları (SPEC §3). Maç ayarları ekranı üretir, oyun okur,
## son seçimler settings.last_match'te hatırlanır.

const MAX_HUMANS: int = 4
const DIFFICULTIES: PackedStringArray = ["easy", "normal", "hard"]
const PRESETS: PackedStringArray = ["classic", "chaos", "bullets_only", "fast", "custom"]
const SIZES: PackedStringArray = ["small", "medium", "large", "huge", "custom"]

var humans: int = 1
var bots: int = 1
var target: int = 10
var size: String = "medium"
var custom_size: Vector2i = Vector2i(12, 7)
## Bot zorluğu (tüm botlar için ortak).
var difficulty: String = "normal"
## Kural seti (MatchRules).
var preset: String = "classic"
## 8 karakterlik harita kodu; boşsa rastgele.
var seed_code: String = ""
## İnsan oyuncuların seçtiği renkler (her zaman MAX_HUMANS adet).
var colors: Array[Color] = []


static func defaults(config: Config) -> MatchConfig:
	var setup := MatchConfig.new()
	setup.target = config.get_int("round.target_default")
	setup.size = config.get_string("grid.default_size")
	setup.custom_size = config.get_int_pair("grid.size_presets." + setup.size)
	setup.difficulty = config.get_string("bots.default_difficulty")
	for i in MAX_HUMANS:
		setup.colors.append(TankPalette.default_for(i))
	return setup


func tank_count() -> int:
	return humans + bots


## Maçın başlamasına engel olan sorunun çeviri anahtarı; sorun yoksa "".
func problem(config: Config) -> String:
	if tank_count() > config.get_int("tank.max_total"):
		return "setup.too_many"
	if tank_count() < 2:
		return "setup.too_few"
	if not seed_code.is_empty() and SeedCode.decode(seed_code.replace("-", "")) < 0:
		return "setup.seed_invalid"
	return ""


## Koddan tohum; kod yoksa `random_seed`.
func seed_value(random_seed: int) -> int:
	if seed_code.is_empty():
		return random_seed
	var decoded := SeedCode.decode(seed_code.replace("-", ""))
	return random_seed if decoded < 0 else decoded


func map_size(config: Config) -> Vector2i:
	if size == "custom":
		return MazeSize.clamp_size(config, custom_size)
	return MazeSize.from_preset(config, size)


## Tüm tankların renkleri (insanlar, sonra botlar), benzerler ayrıştırılmış.
func tank_colors() -> Array[Color]:
	var list: Array[Color] = []
	for i in tank_count():
		list.append(colors[i] if i < humans else TankPalette.default_for(i))
	ColorRules.resolve(list)
	return list


func to_dict() -> Dictionary:
	var color_codes: Array = []
	for color in colors:
		color_codes.append(color.to_html(false))
	return {
		"humans": humans,
		"bots": bots,
		"target": target,
		"size": size,
		"custom_size": [custom_size.x, custom_size.y],
		"difficulty": difficulty,
		"preset": preset,
		"seed": seed_code,
		"colors": color_codes,
	}


## Kayıtlı sözlükten; bozuk ya da sınır dışı her değer güvenli hale getirilir.
static func from_dict(config: Config, data: Dictionary) -> MatchConfig:
	var setup := defaults(config)
	setup.humans = clampi(_number(data, "humans", setup.humans), 1, MAX_HUMANS)
	setup.bots = clampi(_number(data, "bots", setup.bots), 0, config.get_int("bots.max_bots"))
	setup.target = clampi(
		_number(data, "target", setup.target),
		config.get_int("round.target_min"),
		config.get_int("round.target_max")
	)
	setup.size = _choice(data, "size", SIZES, setup.size)
	setup.difficulty = _choice(data, "difficulty", DIFFICULTIES, setup.difficulty)
	setup.preset = _choice(data, "preset", PRESETS, setup.preset)
	var code: Variant = data.get("seed", "")
	if code is String:
		setup.seed_code = code
	var custom: Variant = data.get("custom_size")
	if custom is Array and custom.size() == 2 and _is_number(custom[0]) and _is_number(custom[1]):
		setup.custom_size = MazeSize.clamp_size(config, Vector2i(int(custom[0]), int(custom[1])))
	var saved: Variant = data.get("colors")
	if saved is Array:
		for i in mini(saved.size(), MAX_HUMANS):
			if saved[i] is String and Color.html_is_valid(saved[i]):
				setup.colors[i] = ColorRules.clamp_custom(Color.html(saved[i]))
	return setup


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


static func _number(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	return int(value) if value is int or value is float else fallback


static func _choice(
	data: Dictionary, key: String, allowed: PackedStringArray, fallback: String
) -> String:
	var value: Variant = data.get(key, fallback)
	return value if value is String and allowed.has(value) else fallback
