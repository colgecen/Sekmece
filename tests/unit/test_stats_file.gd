extends GutTest
## İstatistik dosyası okuma / yazma (U-STAT-1'in dosya kısmı).

const PATH := "user://test_tmp/stats.json"


func before_each() -> void:
	_cleanup()


func after_all() -> void:
	_cleanup()
	DirAccess.remove_absolute("user://test_tmp")


func _cleanup() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func test_missing_file_starts_at_zero() -> void:
	var stats := Stats.load_from(PATH)
	assert_eq([stats.matches, stats.wins, stats.losses], [0, 0, 0])


func test_round_trip() -> void:
	var stats := Stats.new()
	stats.record_match(true)
	stats.record_match(false)
	stats.record_match(true)
	assert_eq(stats.save_to(PATH), OK)
	var loaded := Stats.load_from(PATH)
	assert_eq([loaded.matches, loaded.wins, loaded.losses], [3, 2, 1])


func test_damaged_file_is_backed_up() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	for text: String in ["{ nope", '{"version":1,"matches":-5}', '{"version":1,"wins":"x"}']:
		_cleanup()
		FileAccess.open(PATH, FileAccess.WRITE).store_string(text)
		var stats := Stats.load_from(PATH)
		assert_eq([stats.matches, stats.wins, stats.losses], [0, 0, 0], text)
		assert_true(FileAccess.file_exists(PATH + ".bak"), text)
