extends GutTest
## Pencere moduna yalnız "Tam Ekran" ayarı değişince dokunulur: pencere yöneticisinden
## büyütülen ya da tam ekran yapılan pencere başka bir ayara basınca bozulmaz.


func test_an_unchanged_setting_leaves_the_window_alone() -> void:
	assert_eq(App.window_mode_change(false, false), -1)
	assert_eq(App.window_mode_change(true, true), -1)


func test_a_changed_setting_switches_the_mode() -> void:
	assert_eq(App.window_mode_change(true, false), DisplayServer.WINDOW_MODE_FULLSCREEN)
	assert_eq(App.window_mode_change(false, true), DisplayServer.WINDOW_MODE_WINDOWED)
