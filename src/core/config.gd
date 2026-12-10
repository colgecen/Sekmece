class_name Config
extends RefCounted
## data/balance.json yükleyici ve doğrulayıcı.
##
## Bu dosya yalnızca **şemayı** (tür ve aralık kuralları) bilir; oynanış sayılarının kendisi
## balance.json'dadır ve buraya kopyalanmaz. Doğrulama tüm hataları toplar ve her mesaj
## alanın noktalı yolunu içerir (ör. "bullet.speed: ...").
##
## Tür kodları: int / int+ (tam sayı, >= 0 / > 0), num / num+ (sayı, >= 0 / > 0),
## unit+ (0, 1], bool, str, pair_int+ (iki pozitif tam sayı), pair_ratio (0 <= lo <= hi <= 1),
## int_list+ (boş olmayan pozitif tam sayı listesi).

const DEFAULT_PATH: String = "res://data/balance.json"
# Dosya biçimi sürümü (oynanış sayısı değil): şema değişince birlikte artar.
const SCHEMA_VERSION: int = 1
const WILDCARD: String = "*"

const SCHEMA: Dictionary = {
	"schema": "int+",
	"sim": {"tick_hz": "int+", "max_steps_per_frame": "int+"},
	"grid":
	{
		"cell_px": "int+",
		"wall_thickness": "num+",
		"default_size": "str",
		"size_presets": {"*": "pair_int+"},
		"min_size": "pair_int+",
		"max_size": "pair_int+",
		"wall_removal_ratio": "pair_ratio",
	},
	"tank":
	{
		"hull_length": "num+",
		"hull_width": "num+",
		"speed_forward": "num+",
		"speed_backward": "num+",
		"turn_rate_deg": "num+",
		"spawn_min_distance_cells": "int",
		"max_total": "int+",
	},
	"bullet":
	{
		"radius": "num+",
		"speed": "num+",
		"lifetime": "num+",
		"max_per_tank": "int+",
		"fire_interval": "num+",
		"self_hit_grace": "num",
		"muzzle_offset": "num+",
		"auto_fire_default": "bool",
	},
	"round":
	{
		"end_delay": "num",
		"slowmo_scale": "unit+",
		"target_presets": "int_list+",
		"target_min": "int+",
		"target_max": "int+",
		"target_default": "int+",
	},
	"pickups":
	{
		"enabled": "bool",
		"frequency": "str",
		"interval_mean": "num+",
		"interval_jitter": "num",
		"max_on_map": "int",
		"lifetime": "num+",
		"radius": "num+",
		"min_dist_from_tank_cells": "int",
		"min_dist_from_pickup_cells": "int",
		"near_min_cells": "int",
		"near_max_cells": "int",
		"pressure_radius": "num+",
		"round_gap_min": "int+",
		"round_gap_max": "int+",
		"first_delay": "num+",
		"frequency_scale": {"*": "num+"},
	},
	"weapons":
	{
		"laser":
		{"preview_bounces": "int", "beam_parts": "int+", "beam_time": "num+", "radius": "num+"},
		"frag":
		{
			"bomb_speed_scale": "num+",
			"bomb_radius": "num+",
			"fuse_max": "num+",
			"shards": "int+",
			"shard_speed": "num+",
			"shard_life": "num+",
			"shard_radius": "num+",
			"shard_jitter_deg": "num",
		},
		"gatling":
		{
			"bullets": "int+",
			"rate_hz": "num+",
			"spread_deg": "num",
			"speed": "num+",
			"life": "num+",
			"radius": "num+",
			"move_scale": "num+",
		},
		"homing":
		{
			"speed": "num+",
			"turn_rate_deg": "num+",
			"life": "num+",
			"radius": "num+",
			"owner_grace": "num",
			"flow_refresh_ticks": "int+",
		},
		"rc":
		{
			"speed": "num+",
			"turn_rate_deg": "num+",
			"life": "num+",
			"radius": "num+",
			"blast_radius": "num+",
		},
		"shield": {"duration": "num+", "blink_last": "num", "radius": "num+"},
		"drill": {"duration": "num+", "start": "num+", "length": "num+", "radius": "num+"},
	},
	"custom_rules":
	{"max_per_tank": "pair_int+", "lifetime": "pair_int+", "speed_percent": "pair_int+"},
	"presets": {"*": "preset"},
	"bots":
	{
		"max_bots": "int",
		"difficulties":
		{
			"*":
			{
				"reaction": "num",
				"aim_error_deg": "num",
				"predict_bounces": "int",
				"dodge_horizon": "num",
				"think_hz": "int+",
				"bullets_out": "int+",
				"lead": "num",
				"self_check_time": "num",
				"pause_chance": "num",
				"dodge_chance": "num",
			},
		},
		"default_difficulty": "str",
		"angle_scan_step_deg": "num+",
		"rays_per_think": "int+",
		"aim_tolerance_deg": "num+",
		"shot_time": "num+",
	},
	"effects":
	{
		"shake_duration": "num",
		"shake_amplitude": "num",
		"debris_life": "num+",
		"track_max_points": "int+",
		"local_marker_time": "num",
	},
	"replay": {"keep_rounds": "int+"},
}

# Joker altında zorunlu olan adlandırılmış girdiler (SPEC §3, §6).
const REQUIRED_ENTRIES: Dictionary = {
	"grid.size_presets": ["small", "medium", "large", "huge"],
	"pickups.frequency_scale": ["rare", "normal", "often"],
	"presets": ["classic", "chaos", "bullets_only", "fast"],
	"bots.difficulties": ["easy", "normal", "hard"],
}

# Kural setleri, bölümdeki var olan alanları geçersiz kılabilir ve şu ek anahtarı taşıyabilir.
const PRESET_EXTRA_KEYS: Dictionary = {
	"speed_scale": "num+",
}

var errors: PackedStringArray = PackedStringArray()

var _data: Dictionary = {}


static func load_default() -> Config:
	return load_file(DEFAULT_PATH)


static func load_file(path: String) -> Config:
	if not FileAccess.file_exists(path):
		var missing := Config.new()
		missing.errors.append("%s: dosya bulunamadı" % path)
		return missing
	return from_text(FileAccess.get_file_as_string(path))


static func from_text(text: String) -> Config:
	var cfg := Config.new()
	var json := JSON.new()
	if json.parse(text) != OK:
		cfg.errors.append(
			(
				"JSON ayrıştırılamadı (satır %d): %s"
				% [json.get_error_line(), json.get_error_message()]
			)
		)
		return cfg
	if not (json.data is Dictionary):
		cfg.errors.append("kök: nesne bekleniyordu, %s geldi" % type_string(typeof(json.data)))
		return cfg
	return from_dict(json.data)


## Verilen sözlüğü derin kopyalar ve doğrular; girdi değişmez.
static func from_dict(data: Dictionary) -> Config:
	var cfg := Config.new()
	cfg._data = data.duplicate(true)
	cfg._validate()
	return cfg


func is_valid() -> bool:
	return errors.is_empty()


func has_path(path: String) -> bool:
	return _lookup(path) != null


func get_float(path: String) -> float:
	return float(_require(path))


func get_int(path: String) -> int:
	return int(_require(path))


func get_bool(path: String) -> bool:
	return bool(_require(path))


func get_string(path: String) -> String:
	return String(_require(path))


func get_int_pair(path: String) -> Vector2i:
	var pair: Array = _require(path)
	return Vector2i(int(pair[0]), int(pair[1]))


func get_float_pair(path: String) -> PackedFloat64Array:
	var pair: Array = _require(path)
	return PackedFloat64Array([float(pair[0]), float(pair[1])])


func get_int_array(path: String) -> Array[int]:
	var result: Array[int] = []
	for item: Variant in _require(path) as Array:
		result.append(int(item))
	return result


## Ayar verisinin derin kopyası (kural seti uygulamak için).
func snapshot() -> Dictionary:
	return _data.duplicate(true)


## Kural seti (preset) adlarını döndürür.
func get_preset_names() -> PackedStringArray:
	return PackedStringArray((_data.get("presets", {}) as Dictionary).keys())


func _require(path: String) -> Variant:
	var value: Variant = _lookup(path)
	assert(value != null, "balance.json yolu yok: " + path)
	return value


func _lookup(path: String) -> Variant:
	var node: Variant = _data
	for part in path.split("."):
		if not (node is Dictionary) or not (node as Dictionary).has(part):
			return null
		node = (node as Dictionary)[part]
	return node


# --- Doğrulama -----------------------------------------------------------------------------


func _validate() -> void:
	_check_node(_data, SCHEMA, "")
	if errors.is_empty():
		_check_relations()
		_check_presets()
	if errors.is_empty() and int(_data["schema"]) != SCHEMA_VERSION:
		_err("schema", "desteklenen sürüm %d, dosyada %d" % [SCHEMA_VERSION, int(_data["schema"])])


func _err(path: String, message: String) -> void:
	errors.append("%s: %s" % [path if path != "" else "kök", message])


func _join(path: String, key: String) -> String:
	return key if path == "" else path + "." + key


func _check_node(value: Variant, schema: Variant, path: String) -> void:
	if not (schema is Dictionary):
		_check_leaf(value, String(schema), path)
		return
	if not (value is Dictionary):
		_err(path, "nesne bekleniyordu, %s geldi" % type_string(typeof(value)))
		return
	var spec: Dictionary = schema
	var node: Dictionary = value
	for key: String in spec:
		if key != WILDCARD and not node.has(key):
			_err(_join(path, key), "eksik alan")
	for required: String in REQUIRED_ENTRIES.get(path, []):
		if not node.has(required):
			_err(_join(path, required), "eksik zorunlu girdi")
	for key: String in node:
		if spec.has(key):
			_check_node(node[key], spec[key], _join(path, key))
		elif spec.has(WILDCARD):
			_check_node(node[key], spec[WILDCARD], _join(path, key))
		else:
			_err(_join(path, key), "şema dışı alan")


func _check_leaf(value: Variant, kind: String, path: String) -> void:
	match kind:
		"int", "int+":
			_check_number(value, path, true, kind.ends_with("+"))
		"num", "num+":
			_check_number(value, path, false, kind.ends_with("+"))
		"unit+":
			if _check_number(value, path, false, true) and float(value) > 1.0:
				_err(path, "(0, 1] aralığında olmalı, değer: %s" % [value])
		"bool":
			if typeof(value) != TYPE_BOOL:
				_err(path, "true/false bekleniyordu, %s geldi" % type_string(typeof(value)))
		"str":
			if typeof(value) != TYPE_STRING or String(value).is_empty():
				_err(path, "boş olmayan metin bekleniyordu, değer: %s" % [value])
		"pair_int+":
			_check_array(value, path, 2, true)
		"int_list+":
			_check_array(value, path, 0, true)
		"pair_ratio":
			_check_ratio_pair(value, path)
		"preset":
			if not (value is Dictionary):
				_err(path, "nesne bekleniyordu, %s geldi" % type_string(typeof(value)))
		_:
			_err(path, "bilinmeyen şema türü '%s' (kod hatası)" % kind)


## Sayı kurallarını denetler; geçerliyse true döner.
func _check_number(value: Variant, path: String, whole: bool, positive: bool) -> bool:
	var t := typeof(value)
	if t != TYPE_INT and t != TYPE_FLOAT:
		_err(path, "sayı bekleniyordu, %s geldi" % type_string(t))
		return false
	var number := float(value)
	if not is_finite(number):
		_err(path, "sonlu sayı olmalı, değer: %s" % [value])
		return false
	if whole and fmod(number, 1.0) != 0.0:
		_err(path, "tam sayı olmalı, değer: %s" % [value])
		return false
	if positive and number <= 0.0:
		_err(path, "0'dan büyük olmalı, değer: %s" % [value])
		return false
	if not positive and number < 0.0:
		_err(path, "negatif olamaz, değer: %s" % [value])
		return false
	return true


func _check_array(value: Variant, path: String, length: int, positive_ints: bool) -> void:
	if not (value is Array):
		_err(path, "dizi bekleniyordu, %s geldi" % type_string(typeof(value)))
		return
	var items: Array = value
	if length > 0 and items.size() != length:
		_err(path, "%d elemanlı dizi bekleniyordu, %d eleman var" % [length, items.size()])
		return
	if length == 0 and items.is_empty():
		_err(path, "boş olmayan dizi bekleniyordu")
		return
	for i in items.size():
		_check_number(items[i], "%s[%d]" % [path, i], positive_ints, positive_ints)


func _check_ratio_pair(value: Variant, path: String) -> void:
	if not (value is Array) or (value as Array).size() != 2:
		_err(path, "[alt, üst] biçiminde 2 elemanlı dizi bekleniyordu, değer: %s" % [value])
		return
	var pair: Array = value
	for i in 2:
		var t := typeof(pair[i])
		if (t != TYPE_INT and t != TYPE_FLOAT) or not is_finite(float(pair[i])):
			_err(path, "sayı çifti bekleniyordu, değer: %s" % [value])
			return
	var low := float(pair[0])
	var high := float(pair[1])
	if low < 0.0 or high > 1.0 or low > high:
		_err(path, "0 <= alt <= üst <= 1 olmalı, değer: %s" % [value])


# --- Alanlar arası ilişkiler (yalnız yapı geçerliyken) ---------------------------------------


func _check_relations() -> void:
	var min_size := get_int_pair("grid.min_size")
	var max_size := get_int_pair("grid.max_size")
	if min_size.x > max_size.x or min_size.y > max_size.y:
		_err("grid.min_size", "grid.max_size'dan büyük olamaz: %s > %s" % [min_size, max_size])
	var presets: Dictionary = _lookup("grid.size_presets")
	for key: String in presets:
		var size := get_int_pair("grid.size_presets." + key)
		if size.x < min_size.x or size.y < min_size.y or size.x > max_size.x or size.y > max_size.y:
			_err("grid.size_presets." + key, "min/max sınırları dışında: %s" % size)
	if not presets.has(get_string("grid.default_size")):
		_err("grid.default_size", "size_presets içinde yok: %s" % get_string("grid.default_size"))

	var low := get_int("round.target_min")
	var high := get_int("round.target_max")
	if low > high:
		_err("round.target_min", "target_max'tan büyük olamaz: %d > %d" % [low, high])
	var default_target := get_int("round.target_default")
	if default_target < low or default_target > high:
		_err("round.target_default", "[%d, %d] dışında: %d" % [low, high, default_target])
	for target in get_int_array("round.target_presets"):
		if target < low or target > high:
			_err("round.target_presets", "[%d, %d] dışında değer: %d" % [low, high, target])

	_check_frequency(get_string("pickups.frequency"), "pickups.frequency")
	for key: String in ["max_per_tank", "lifetime", "speed_percent"]:
		var limits := get_int_pair("custom_rules." + key)
		if limits.x > limits.y:
			_err("custom_rules." + key, "alt sınır üstten büyük: %s" % limits)

	var difficulty := get_string("bots.default_difficulty")
	if not (_lookup("bots.difficulties") as Dictionary).has(difficulty):
		_err("bots.default_difficulty", "difficulties içinde yok: %s" % difficulty)
	if get_int("bots.max_bots") >= get_int("tank.max_total"):
		_err("bots.max_bots", "tank.max_total'dan küçük olmalı (en az 1 insan)")


func _check_presets() -> void:
	var presets: Dictionary = _lookup("presets")
	for preset_name: String in presets:
		var base := "presets." + preset_name
		var sections: Dictionary = presets[preset_name]
		for section_name: String in sections:
			var section_path := _join(base, section_name)
			var target: Variant = _data.get(section_name)
			if section_name == "presets" or not (target is Dictionary):
				_err(section_path, "bilinmeyen bölüm")
			elif not (sections[section_name] is Dictionary):
				_err(section_path, "nesne bekleniyordu")
			else:
				_check_preset_section(sections[section_name], section_name, section_path)


func _check_preset_section(overrides: Dictionary, section_name: String, path: String) -> void:
	for key: String in overrides:
		var field_path := _join(path, key)
		var schema_kind: Variant = _schema_of(section_name + "." + key)
		if PRESET_EXTRA_KEYS.has(key) and schema_kind == null:
			_check_leaf(overrides[key], PRESET_EXTRA_KEYS[key], field_path)
		elif schema_kind is String and schema_kind != "preset":
			_check_leaf(overrides[key], schema_kind, field_path)
			if section_name == "pickups" and key == "frequency":
				_check_frequency(overrides[key], field_path)
		else:
			_err(field_path, "şema dışı alan")


func _check_frequency(value: Variant, path: String) -> void:
	if value is String and not (_lookup("pickups.frequency_scale") as Dictionary).has(value):
		_err(path, "frequency_scale içinde yok: %s" % value)


## Şemadaki bir yaprağın tür kodunu döndürür; yoksa ya da yaprak değilse null.
func _schema_of(path: String) -> Variant:
	var node: Variant = SCHEMA
	for part in path.split("."):
		if not (node is Dictionary) or not (node as Dictionary).has(part):
			return null
		node = (node as Dictionary)[part]
	return node if node is String else null
