class_name MatchRules
extends RefCounted
## Kural setini (SPEC §6) temel ayarın üstüne uygular ve maça özel yeni bir Config döner.
## "custom" seti Ayarlar > Gelişmiş Maç değerlerinden kurulur.

const CUSTOM: String = "custom"


static func apply(base: Config, preset: String, custom: Dictionary = {}) -> Config:
	var data := base.snapshot()
	var presets: Dictionary = data["presets"]
	var overrides: Dictionary = (
		_custom_overrides(base, custom) if preset == CUSTOM else presets.get(preset, {})
	)
	for section: String in overrides:
		var changes: Dictionary = overrides[section]
		for key: String in changes:
			if key == "speed_scale":
				_scale_speeds(data[section], changes[key])
			else:
				data[section][key] = changes[key]
	return Config.from_dict(data)


## Kayıtlı özel değerler; eksik ya da bozuk olan temel ayara, sınır dışı olan sınıra döner.
static func custom_values(base: Config, saved: Dictionary) -> Dictionary:
	var frequency: Variant = saved.get("frequency")
	if not (frequency is String and base.has_path("pickups.frequency_scale." + frequency)):
		frequency = base.get_string("pickups.frequency")
	return {
		"max_bullets":
		_bounded(base, saved, "max_bullets", "max_per_tank", base.get_int("bullet.max_per_tank")),
		"lifetime":
		_bounded(base, saved, "lifetime", "lifetime", roundi(base.get_float("bullet.lifetime"))),
		"tank_speed": _bounded(base, saved, "tank_speed", "speed_percent", 100),
		"bullet_speed": _bounded(base, saved, "bullet_speed", "speed_percent", 100),
		"frequency": frequency,
	}


static func _bounded(
	base: Config, saved: Dictionary, key: String, limit: String, fallback: int
) -> int:
	var value: Variant = saved.get(key)
	if not (value is int or value is float) or not is_finite(value):
		return fallback
	var bounds := base.get_int_pair("custom_rules." + limit)
	return int(clampf(value, bounds.x, bounds.y))


static func _custom_overrides(base: Config, saved: Dictionary) -> Dictionary:
	var values := custom_values(base, saved)
	return {
		"bullet":
		{
			"max_per_tank": values["max_bullets"],
			"lifetime": float(values["lifetime"]),
			"speed_scale": values["bullet_speed"] / 100.0,
		},
		"tank": {"speed_scale": values["tank_speed"] / 100.0},
		"pickups": {"frequency": values["frequency"]},
	}


## Bölümdeki bütün hız alanlarını (speed, speed_forward, ...) çarpar.
static func _scale_speeds(section: Dictionary, scale: float) -> void:
	for key: String in section:
		if key == "speed" or key.begins_with("speed_"):
			section[key] = float(section[key]) * scale
