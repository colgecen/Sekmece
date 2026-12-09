class_name UserDataMigration
extends RefCounted
## Oyun adı "TankTrouble"dan "Sekmece"ye değişince `user://` klasörü de değişti. İlk açılışta
## eski klasördeki ayar, istatistik ve tekrarlar kopyalanır; eskiler silinmez.

const OLD_NAME: String = "TankTrouble"
const FILES: PackedStringArray = ["settings.json", "stats.json"]
const REPLAYS: String = "replays"


## Eski sürümün veri klasörü (Godot'un varsayılan yeri).
static func old_directory() -> String:
	return OS.get_data_dir().path_join("godot/app_userdata").path_join(OLD_NAME)


## Yeni klasörde hiç veri yoksa eskileri kopyalar; bir şey kopyalandıysa true.
static func migrate(from: String, to: String) -> bool:
	if not DirAccess.dir_exists_absolute(from):
		return false
	for name in FILES:
		if FileAccess.file_exists(to.path_join(name)):
			return false
	var sources := PackedStringArray()
	for name in FILES:
		if FileAccess.file_exists(from.path_join(name)):
			sources.append(name)
	var replays := from.path_join(REPLAYS)
	if DirAccess.dir_exists_absolute(replays):
		for name in DirAccess.get_files_at(replays):
			sources.append(REPLAYS.path_join(name))
	for name in sources:
		DirAccess.make_dir_recursive_absolute(to.path_join(name).get_base_dir())
		DirAccess.copy_absolute(from.path_join(name), to.path_join(name))
	return not sources.is_empty()
