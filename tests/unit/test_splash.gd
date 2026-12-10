extends UiTestBase
## T-114: açılış ekranı: simge, ad, kısa tanım; kısa sürer, tuşla geçilir.


func _splash() -> SplashScreen:
	var splash := SplashScreen.new()
	add_child_autofree(splash)
	return splash


func test_shows_the_icon_the_name_and_a_short_line() -> void:
	var splash := _splash()
	assert_not_null(splash.icon.texture)
	assert_eq(splash.title.text, tr("app.name"))
	assert_eq(splash.tagline.text, tr("splash.tagline"))
	assert_lt(splash.tagline.text.length(), 50, "çok kısa")


func test_it_leaves_by_itself() -> void:
	var splash := _splash()
	splash.advance(1.0)
	assert_false(splash.is_queued_for_deletion(), "en az 1 sn görünür")
	splash.advance(1.0)
	assert_true(splash.is_queued_for_deletion())


func test_a_key_skips_it() -> void:
	var splash := _splash()
	splash._input(_key(KEY_SPACE, true))
	assert_true(splash.is_queued_for_deletion())


func test_an_embedded_app_has_no_splash() -> void:
	var app := _app()
	await wait_process_frames(2)
	assert_true(app.find_children("*", "SplashScreen", true, false).is_empty())
