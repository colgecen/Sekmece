extends GutTest
## U-I18N-1 (tam ve tekil anahtarlar), U-I18N-2 (dil seçimi) ve gömülü metin denetimi.

const CSV := "res://locale/translations.csv"


func _keys() -> Dictionary:
	var file := FileAccess.open(CSV, FileAccess.READ)
	assert_eq(Array(file.get_csv_line()), ["keys", "en", "tr"])
	var keys := {}
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		assert_eq(row.size(), 3, "%s" % [row])
		assert_false(keys.has(row[0]), "yinelenen: " + row[0])
		assert_false(row[1].strip_edges().is_empty() or row[2].strip_edges().is_empty(), row[0])
		keys[row[0]] = [row[1], row[2]]
	return keys


func test_every_key_has_both_languages_and_matching_placeholders() -> void:
	var keys := _keys()
	assert_gt(keys.size(), 80)
	var pattern := RegEx.create_from_string("%[-0-9.]*[sdf]")
	var mismatched: Array[String] = []
	for key: String in keys:
		var found: Array = []
		for text: String in keys[key]:
			found.append(
				pattern.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())
			)
		if found[0] != found[1]:
			mismatched.append(key)
	assert_eq(mismatched, [] as Array[String])


func _sources(path: String, into: Array[String]) -> void:
	var dir := DirAccess.open(path)
	for sub in dir.get_directories():
		_sources(path.path_join(sub), into)
	for file in dir.get_files():
		if file.ends_with(".gd"):
			into.append(path.path_join(file))


func test_every_literal_tr_key_exists() -> void:
	var keys := _keys()
	var files: Array[String] = []
	_sources("res://src", files)
	var pattern := RegEx.create_from_string('\\btr\\("([a-z0-9_.]+)"\\)')
	var missing: Array[String] = []
	for file in files:
		for found in pattern.search_all(FileAccess.get_file_as_string(file)):
			if not keys.has(found.get_string(1)):
				missing.append("%s: %s" % [file, found.get_string(1)])
	assert_eq(missing, [] as Array[String])


func test_no_user_text_is_hard_coded_in_the_game_or_ui() -> void:
	var files: Array[String] = []
	_sources("res://src/game", files)
	_sources("res://src/ui", files)
	# Görünen metin atamaları: harf içeren sabit dizge olamaz.
	var pattern := RegEx.create_from_string(
		'(?:\\.text|tooltip_text|placeholder_text|\\.title)\\s*=\\s*"[^"%]*\\p{L}{2,}'
	)
	var offenders: Array[String] = []
	for file in files:
		for found in pattern.search_all(FileAccess.get_file_as_string(file)):
			offenders.append("%s: %s" % [file, found.get_string()])
	assert_eq(offenders, [] as Array[String])


func test_system_language_picks_turkish_only_for_tr() -> void:
	for system: String in ["tr", "tr_TR", "tr_CY", "TR"]:
		assert_eq(I18n.resolve("auto", system), "tr", system)
	for system: String in ["en", "en_US", "de", "ja", "az", "", "t"]:
		assert_eq(I18n.resolve("auto", system), "en", "'%s'" % system)


func test_user_choice_wins_over_the_system() -> void:
	assert_eq(I18n.resolve("tr", "en_US"), "tr")
	assert_eq(I18n.resolve("en", "tr_TR"), "en")
	assert_eq(I18n.resolve("nonsense", "tr_TR"), "tr", "geçersiz ayar = otomatik")


func test_apply_switches_the_visible_language_at_once() -> void:
	var before := TranslationServer.get_locale()
	I18n.apply("en")
	assert_eq(tr("menu.play"), "Play")
	I18n.apply("tr")
	assert_eq(tr("menu.play"), "Oyna")
	TranslationServer.set_locale(before)
