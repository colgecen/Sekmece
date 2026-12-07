class_name UiTestBase
extends InputTestBase
## Arayüz testleri: dosyaya dokunmayan uygulama ve gezinti yardımcıları.


func _app() -> App:
	var app: App = load("res://src/ui/app.tscn").instantiate()
	app.settings_path = ""
	app.stats_path = ""
	add_child_autofree(app)
	return app


## Klavye / kol eylemini gerçek girdi hattından geçirir.
func _press(action: String) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await wait_process_frames(1)


func _focused() -> Control:
	return get_viewport().gui_get_focus_owner()


## `root` altında metni verilen düğme.
func _button(root: Node, text: String) -> Button:
	for child in root.find_children("*", "Button", true, false):
		if (child as Button).text == text:
			return child
	return null
