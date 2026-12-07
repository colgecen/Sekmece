class_name InputTestBase
extends GutTest
## Girdi testleri için sahte tuş olayları.


func _key(code: Key, down: bool, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	event.location = location
	return event


func _router(modes: Array) -> InputRouter:
	var players: Array[PlayerControls] = []
	for i in modes.size():
		var controls := PlayerControls.defaults(i)
		controls.mode = modes[i]
		players.append(controls)
	return InputRouter.new(players)
