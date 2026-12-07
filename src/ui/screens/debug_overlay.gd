class_name DebugOverlay
extends CanvasLayer
## F3 hata ayıklama kaplaması: adım süresi, mermi sayısı, harita kodu, FPS.

var _label: Label = Label.new()


func _init() -> void:
	layer = 10
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label.add_theme_font_override("font", UiTheme.REGULAR)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.position = Vector2(Tokens.SPACE_M, Tokens.HUD_HEIGHT + Tokens.SPACE_S)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Tokens.TEXT)
	_label.add_theme_color_override("font_outline_color", Tokens.BG)
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)


func refresh(step_usec: int, bullets: int, seed_value: int) -> void:
	_label.text = (
		"\n"
		. join(
			[
				tr("debug.fps") % int(Engine.get_frames_per_second()),
				tr("debug.tick") % (maxi(step_usec, 0) / 1000.0),
				tr("debug.bullets") % bullets,
				tr("debug.seed") % SeedCode.encode(seed_value),
			]
		)
	)


func text() -> String:
	return _label.text
