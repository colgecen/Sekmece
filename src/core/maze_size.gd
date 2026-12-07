class_name MazeSize
extends RefCounted
## Harita boyutu ön ayarları ve özel boyut sınırları. Sayılar balance.json'dan okunur.


## Bilinmeyen ön ayar adında (ör. eski ayar dosyası) varsayılan boyuta döner.
static func from_preset(config: Config, preset: String) -> Vector2i:
	var path := "grid.size_presets." + preset
	if not config.has_path(path):
		path = "grid.size_presets." + config.get_string("grid.default_size")
	return config.get_int_pair(path)


static func is_allowed(config: Config, size: Vector2i) -> bool:
	return size == clamp_size(config, size)


static func clamp_size(config: Config, size: Vector2i) -> Vector2i:
	return size.clamp(config.get_int_pair("grid.min_size"), config.get_int_pair("grid.max_size"))
