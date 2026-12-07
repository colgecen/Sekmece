class_name ReplayStore
extends RefCounted
## `user://replays/*.ttr`: son `keep` tur. Yazma atomiktir (.tmp, sonra yeniden adlandırma).

const EXTENSION: String = ".ttr"

var directory: String
var keep: int = 1


func _init(path: String, keep_rounds: int) -> void:
	directory = path
	keep = maxi(keep_rounds, 1)


## Kayıt dosyaları, eskiden yeniye.
func files() -> PackedStringArray:
	var names := PackedStringArray()
	if not DirAccess.dir_exists_absolute(directory):
		return names
	for file in DirAccess.get_files_at(directory):
		if file.ends_with(EXTENSION):
			names.append(file)
	names.sort()
	return names


func save(replay: Replay) -> Error:
	var made := DirAccess.make_dir_recursive_absolute(directory)
	if made != OK:
		return made
	var existing := files()
	var number := 1
	if not existing.is_empty():
		number = existing[existing.size() - 1].get_basename().to_int() + 1
	var path := directory.path_join("%010d%s" % [number, EXTENSION])
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(replay.to_bytes())
	file.close()
	var renamed := DirAccess.rename_absolute(path + ".tmp", path)
	existing = files()
	for i in existing.size() - keep:
		DirAccess.remove_absolute(directory.path_join(existing[i]))
	return renamed


## En yeni okunabilen kayıt; yoksa null.
func load_latest() -> Replay:
	var names := files()
	for i in range(names.size() - 1, -1, -1):
		var bytes := FileAccess.get_file_as_bytes(directory.path_join(names[i]))
		var replay := Replay.from_bytes(bytes)
		if replay != null:
			return replay
	return null
