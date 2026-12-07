class_name ConfigTestBase
extends GutTest
## Config testleri için ortak yardımcılar.

const BALANCE_PATH := "res://data/balance.json"


func _raw() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BALANCE_PATH))
	assert(parsed is Dictionary)
	return (parsed as Dictionary).duplicate(true)


## "a.b.c" yolundaki değeri değiştirir (yoksa ekler). Sözlüğü yerinde düzenler.
func _assign(data: Dictionary, path: String, value: Variant) -> Dictionary:
	var parts := path.split(".")
	var node: Dictionary = data
	for i in parts.size() - 1:
		node = node[parts[i]]
	node[parts[parts.size() - 1]] = value
	return data


func _remove(data: Dictionary, path: String) -> Dictionary:
	var parts := path.split(".")
	var node: Dictionary = data
	for i in parts.size() - 1:
		node = node[parts[i]]
	assert(node.erase(parts[parts.size() - 1]), "test hatası: yol yok: " + path)
	return data


func _errors_of(data: Dictionary) -> PackedStringArray:
	return Config.from_dict(data).errors


func _assert_rejected_naming(data: Dictionary, field: String) -> void:
	var cfg := Config.from_dict(data)
	assert_false(cfg.is_valid(), "%s: geçersiz sayılmalıydı" % field)
	var named := false
	for e in cfg.errors:
		if e.contains(field):
			named = true
	assert_true(named, "hata mesajı '%s' alanını içermeli: %s" % [field, cfg.errors])
