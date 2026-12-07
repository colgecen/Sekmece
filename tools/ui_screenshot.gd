extends Node
## Bir arayüz ekranının görüntüsünü ekran dışı viewport'ta alır.
## godot --path . tools/ui_screenshot.tscn -- <ekran> <tr|en> <GxY> <çıktı.png>
## Ekranlar: font (yazı örneği); diğerleri App üzerinden (T-052 ve sonrası).


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var screen := args[0]
	var resolution := args[2].split("x")
	TranslationServer.set_locale(args[1])
	var target := SubViewport.new()
	target.size = Vector2i(resolution[0].to_int(), resolution[1].to_int())
	target.size_2d_override = Vector2i(1280, 720)
	target.size_2d_override_stretch = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(target)
	_build(screen, target)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error := target.get_texture().get_image().save_png(args[3])
	get_tree().quit(0 if error == OK else 1)


func _build(screen: String, target: SubViewport) -> void:
	RenderingServer.set_default_clear_color(Tokens.BG)
	if screen == "font":
		_font_sample(target)


func _font_sample(target: SubViewport) -> void:
	var column := VBoxContainer.new()
	column.theme = UiTheme.build()
	column.position = Vector2(64, 48)
	target.add_child(column)
	var samples: Array = [
		[Tokens.FONT_SCORE, "ZAFER  YENİLGİ  1000"],
		[Tokens.FONT_TITLE, "İIıi ĞğŞşÖöÜüÇç"],
		[Tokens.FONT_HEADING, "Oyna · Ayarlar · Çıkış · Başlat"],
		[Tokens.FONT_BODY, "Oyuncu 2 oyun kolu çıktı. Geri tak ya da Enter'a bas"],
		[Tokens.FONT_SMALL, "VICTORY DEFEAT 0123456789"],
	]
	for sample: Array in samples:
		var label := Label.new()
		label.text = sample[1]
		label.add_theme_font_size_override("font_size", sample[0])
		column.add_child(label)
