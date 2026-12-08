extends UiTestBase
## UI §7: %150 arayüz ölçeğinde (mantıksal 853x480) hiçbir düğme ekran dışında kalmaz.
## İki dilde de sınanır: makinenin diline bağlı kalınırsa uzun metin taşması gözden kaçar.

const SMALL := Vector2i(853, 480)
const LANGUAGES := ["tr", "en"]


func after_all() -> void:
	TranslationServer.set_locale("tr")


func _small_app(language: String) -> App:
	var viewport := SubViewport.new()
	viewport.size = SMALL
	add_child_autofree(viewport)
	var app: App = load("res://src/ui/app.tscn").instantiate()
	app.settings_path = ""
	app.stats_path = ""
	app.settings = Settings.new()
	app.settings.language = language
	viewport.add_child(app)
	return app


## Kaydırılabilir alanların dışındaki görünür düğmelerden ekrana sığmayanlar.
func _outside(screen: Node) -> Array[String]:
	var area := Rect2(Vector2.ZERO, Vector2(SMALL)).grow(0.5)
	var found: Array[String] = []
	for button: Button in screen.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree():
			continue
		var scrolled := false
		var parent := button.get_parent()
		while parent != null:
			scrolled = scrolled or parent is ScrollContainer
			parent = parent.get_parent()
		var rect := button.get_global_rect()
		# Kaydırılan içerik dikeyde taşabilir ama yatayda taşamaz.
		var fits := area.encloses(rect)
		if scrolled:
			fits = rect.position.x >= area.position.x and rect.end.x <= area.end.x
		if not fits:
			found.append("%s %s" % [button.text, rect])
	return found


func test_menu_and_settings_fit(language: String = use_parameters(LANGUAGES)) -> void:
	var app := _small_app(language)
	await wait_process_frames(3)
	assert_eq(_outside(app.screen), [] as Array[String], "menü")
	app.show_screen(&"settings")
	await wait_process_frames(3)
	var settings := app.screen as SettingsScreen
	for tab in 6:
		settings.show_tab(tab)
		await wait_process_frames(3)
		assert_eq(_outside(settings), [] as Array[String], "ayar sekmesi %d" % tab)


## Oyuncular ekran açıldıktan sonra tek tek eklenir: satırlar genişledikçe yerleşim uymalı.
func test_crowded_match_setup_fits(language: String = use_parameters(LANGUAGES)) -> void:
	var app := _small_app(language)
	app.show_screen(&"setup")
	await wait_process_frames(2)
	var setup := app.screen as MatchSetup
	setup.size_choice.choose(4)
	for humans in range(setup.player_rows(), MatchConfig.MAX_HUMANS + 1):
		await wait_process_frames(3)
		assert_eq(_outside(setup), [] as Array[String], "%d oyuncu" % humans)
		setup.add_player()


func test_pause_result_and_replay_fit(language: String = use_parameters(LANGUAGES)) -> void:
	var app := _small_app(language)
	await wait_process_frames(1)
	var config := _two_humans(app)
	config.bots = 6
	config.target = 1
	app.start_match(config, 3)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.set_process(false)
	game.pause()
	await wait_process_frames(3)
	assert_eq(_outside(app.overlay), [] as Array[String], "duraklatma")
	game.resume()
	game.tally.shots[0] = 9
	game.tally.kills[0] = 3
	game.tally.self_hits[1] = 1
	for i in 8:
		game.sim.tanks[i].alive = i == 0
	game.advance(1.0 / 60.0)
	await wait_process_frames(3)
	assert_eq(_outside(app.overlay), [] as Array[String], "maç sonu")
	_button(app.overlay, tr("end.watch")).pressed.emit()
	await wait_process_frames(3)
	assert_eq(_outside(app.overlay), [] as Array[String], "tekrar")
