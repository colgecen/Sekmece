class_name Stats
extends RefCounted
## Ana ekrandaki maç sayaçları (SPEC §12), user://stats.json. Maç = bitirilmiş maç.

const VERSION: int = 1
const DEFAULT_PATH: String = "user://stats.json"
const FIELDS: PackedStringArray = ["matches", "wins", "losses"]

var matches: int = 0
var wins: int = 0
var losses: int = 0


## Biten maçı sayar; `won`: Oyuncu 1 hedefe ilk ulaşan mıydı.
func record_match(won: bool) -> void:
	matches += 1
	if won:
		wins += 1
	else:
		losses += 1


## Bozuk dosya .bak'a taşınır ve sıfırdan başlanır.
static func load_from(path: String) -> Stats:
	var stats := Stats.new()
	var source := JsonFile.source(path)
	if source.is_empty():
		return stats
	var data: Variant = JsonFile.parse(source)
	if not (data is Dictionary) or not stats._read(data):
		DirAccess.rename_absolute(source, path + ".bak")
		return Stats.new()
	return stats


func save_to(path: String) -> Error:
	return JsonFile.write(
		path, {"version": VERSION, "matches": matches, "wins": wins, "losses": losses}
	)


func _read(data: Dictionary) -> bool:
	for field in FIELDS:
		var value: Variant = data.get(field, 0)
		if not (value is int or value is float) or value < 0:
			return false
		set(field, int(value))
	return true
