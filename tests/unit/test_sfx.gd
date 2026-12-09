extends UiTestBase
## T-093: ses veri yolları, ayarlar, olaylardan tetikleme ve sınırlama.

const FRAME := 1.0 / 60.0


func after_all() -> void:
	Sfx.apply_volumes(1.0, 1.0)


func _sfx() -> Sfx:
	var sfx: Sfx = add_child_autofree(Sfx.new())
	sfx.set_process(false)
	return sfx


func _events(types: Array) -> EventQueue:
	var queue := EventQueue.new()
	for type: int in types:
		queue.push(type, 0.0, 0.0, 0, 0)
	return queue


func _volume(bus: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func test_effects_bus_feeds_master() -> void:
	_sfx()
	var effects := AudioServer.get_bus_index(Sfx.BUS)
	assert_gt(effects, 0)
	assert_eq(AudioServer.get_bus_send(effects), &"Master")
	_sfx()
	var count := 0
	for i in AudioServer.bus_count:
		if AudioServer.get_bus_name(i) == Sfx.BUS:
			count += 1
	assert_eq(count, 1, "ikinci kez eklenmez")


func test_volumes_follow_the_settings_and_zero_mutes() -> void:
	_sfx()
	Sfx.apply_volumes(0.5, 0.25)
	assert_almost_eq(_volume("Master"), linear_to_db(0.5), 0.01)
	assert_almost_eq(_volume(Sfx.BUS), linear_to_db(0.25), 0.01)
	Sfx.apply_volumes(1.0, 0.0)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS)))
	assert_false(AudioServer.is_bus_mute(0))
	Sfx.apply_volumes(1.0, 1.0)
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS)))


func test_each_event_has_its_sound() -> void:
	var sfx := _sfx()
	var expected := {
		EventQueue.Type.FIRE: "fire",
		EventQueue.Type.BOUNCE: "bounce",
		EventQueue.Type.DEATH: "explosion",
		EventQueue.Type.EXPLOSION: "explosion",
		EventQueue.Type.PICKUP: "pickup",
		EventQueue.Type.LASER: "laser",
	}
	for type: int in expected:
		sfx.advance(1.0)
		var before: int = sfx.played.get(expected[type], 0)
		sfx.on_events(_events([type]))
		sfx.flush()
		assert_eq(sfx.played.get(expected[type], 0), before + 1, expected[type])
	sfx.on_events(_events([EventQueue.Type.PICKUP_SPAWN]))
	var total := 0
	for count: int in sfx.played.values():
		total += count
	sfx.flush()
	var after := 0
	for count: int in sfx.played.values():
		after += count
	assert_eq(after, total, "kutu doğuşu sessiz")


func test_many_bounces_in_one_frame_play_once_and_are_spaced() -> void:
	var sfx := _sfx()
	var bounces: Array = []
	for i in 40:
		bounces.append(EventQueue.Type.BOUNCE)
	# Bir karede birden çok sim adımı olabilir.
	sfx.on_events(_events(bounces))
	sfx.on_events(_events(bounces))
	sfx.flush()
	assert_eq(sfx.played["bounce"], 1)
	for frame in 60:
		sfx.advance(1.0 / 240.0)
		sfx.on_events(_events([EventQueue.Type.BOUNCE]))
		sfx.flush()
	assert_between(sfx.played["bounce"], 4, 7, "0.25 sn'de en çok ~5")


func test_a_kill_with_a_blast_booms_once() -> void:
	var sfx := _sfx()
	sfx.on_events(_events([EventQueue.Type.DEATH, EventQueue.Type.EXPLOSION]))
	sfx.flush()
	assert_eq(sfx.played["explosion"], 1)


func test_playing_creates_no_new_nodes() -> void:
	var sfx := _sfx()
	var nodes := sfx.get_child_count()
	for frame in 200:
		sfx.advance(0.2)
		sfx.on_events(_events([EventQueue.Type.FIRE, EventQueue.Type.BOUNCE]))
		sfx.flush()
	assert_eq(sfx.get_child_count(), nodes)


func test_menu_buttons_click() -> void:
	var app := _app()
	await wait_process_frames(2)
	_button(app.screen, tr("menu.settings")).grab_focus()
	await _press("ui_accept")
	await wait_process_frames(2)
	assert_eq(app.sfx.played.get("menu", 0), 1)
	assert_true(app.screen is SettingsScreen)


func test_audio_sliders_change_the_buses_at_once() -> void:
	var app := _app()
	app.show_screen(&"settings")
	await wait_process_frames(2)
	var settings := app.screen as SettingsScreen
	settings.show_tab(1)
	await wait_process_frames(1)
	settings.sliders["audio.master"].value = 60
	settings.sliders["audio.sfx"].value = 30
	assert_almost_eq(_volume("Master"), linear_to_db(0.6), 0.01)
	assert_almost_eq(_volume(Sfx.BUS), linear_to_db(0.3), 0.01)
	assert_almost_eq(app.settings.sfx_volume, 0.3, 1e-9)


func test_a_game_plays_its_events() -> void:
	var app := _app()
	app.start_match(_two_humans(app), 5)
	await wait_process_frames(2)
	var game := app.screen as GameRoot
	game.set_process(false)
	game._unhandled_input(_key(KEY_Q, true))
	game.advance(FRAME)
	assert_eq(app.sfx.played.get("fire", 0), 1)


func test_a_limiter_keeps_stacked_sounds_from_clipping() -> void:
	_sfx()
	_sfx()
	var bus := AudioServer.get_bus_index(Sfx.BUS)
	var limiters := 0
	for i in AudioServer.get_bus_effect_count(bus):
		var limiter := AudioServer.get_bus_effect(bus, i) as AudioEffectHardLimiter
		if limiter != null:
			limiters += 1
			assert_lte(limiter.ceiling_db, 0.0)
			assert_true(AudioServer.is_bus_effect_enabled(bus, i))
	assert_eq(limiters, 1)
