extends GutTest
## Oyunun adı değişince user:// klasörü de değişir: eski ayar, istatistik ve tekrarlar taşınır.

const ROOT := "user://test_tmp/migration"


func before_each() -> void:
	_cleanup(ROOT)


func after_all() -> void:
	_cleanup(ROOT)
	DirAccess.remove_absolute("user://test_tmp")


func _cleanup(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		_cleanup(folder.path_join(name))
	DirAccess.remove_absolute(folder)


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_old_files_are_copied_into_the_new_folder() -> void:
	var old := ROOT.path_join("old")
	var new := ROOT.path_join("new")
	_write(old.path_join("settings.json"), "ayarlar")
	_write(old.path_join("stats.json"), "sayaçlar")
	_write(old.path_join("replays/0000000001.ttr"), "tur")
	assert_true(UserDataMigration.migrate(old, new))
	assert_eq(FileAccess.get_file_as_string(new.path_join("settings.json")), "ayarlar")
	assert_eq(FileAccess.get_file_as_string(new.path_join("stats.json")), "sayaçlar")
	assert_eq(FileAccess.get_file_as_string(new.path_join("replays/0000000001.ttr")), "tur")
	# Eskisi silinmez: geri dönmek isteyen kaybetmesin.
	assert_true(FileAccess.file_exists(old.path_join("settings.json")))


func test_existing_new_data_is_never_overwritten() -> void:
	var old := ROOT.path_join("old")
	var new := ROOT.path_join("new")
	_write(old.path_join("settings.json"), "eski")
	_write(old.path_join("stats.json"), "eski")
	_write(new.path_join("stats.json"), "yeni")
	assert_false(UserDataMigration.migrate(old, new))
	assert_eq(FileAccess.get_file_as_string(new.path_join("stats.json")), "yeni")
	assert_false(FileAccess.file_exists(new.path_join("settings.json")))


func test_nothing_to_migrate_is_fine() -> void:
	assert_false(UserDataMigration.migrate(ROOT.path_join("yok"), ROOT.path_join("new")))
	assert_false(DirAccess.dir_exists_absolute(ROOT.path_join("new")))
