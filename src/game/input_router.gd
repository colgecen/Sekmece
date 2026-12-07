class_name InputRouter
extends RefCounted
## Klavye olaylarını tank başına InputFrame'e çevirir (CONTROLS). Çekirdek yalnız InputFrame görür.
## Olay tabanlıdır: bir kareden kısa vuruş da bir sonraki tick'e ulaşır.

var players: Array[PlayerControls] = []
## Her tick yeniden doldurulan çerçeveler (oyuncu sırasıyla).
var frames: Array[InputFrame] = []

var _held: Dictionary = {}
# Son örneklemeden beri basılanlar (bırakılmış olsalar da).
var _tapped: Dictionary = {}


func _init(player_controls: Array[PlayerControls]) -> void:
	players = player_controls
	for i in players.size():
		frames.append(InputFrame.new())


func handle_event(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	# Konum yalnız ayrım gereken tuşlarda (Shift vb.) doludur; iki biçimi de kaydet.
	_set_code(PlayerControls.code(key.physical_keycode), key.pressed)
	if key.location != KEY_LOCATION_UNSPECIFIED:
		_set_code(PlayerControls.code(key.physical_keycode, key.location), key.pressed)


## Basılı her şeyi bırak (pencere odağı kaybında tuş takılı kalmasın).
func release_all() -> void:
	_held.clear()
	_tapped.clear()


## Bu tick'in girdileri. Basış kenarları bir kez bildirilir.
func sample() -> Array[InputFrame]:
	for i in players.size():
		_fill(players[i], frames[i])
	_tapped.clear()
	return frames


func _set_code(code: int, pressed: bool) -> void:
	if pressed:
		_held[code] = true
		_tapped[code] = true
	else:
		_held.erase(code)


func _is_down(code: int) -> bool:
	return _held.has(code) or _tapped.has(code)


func _axis(negative: int, positive: int) -> int:
	return int(_is_down(positive)) - int(_is_down(negative))


func _fill(controls: PlayerControls, frame: InputFrame) -> void:
	frame.fire = _is_down(controls.fire)
	frame.fire_pressed = _tapped.has(controls.fire)
	if controls.mode == PlayerControls.Mode.CLASSIC:
		frame.thrust = _axis(controls.down, controls.up)
		frame.turn = _axis(controls.left, controls.right)
	else:
		# Ekran koordinatı: doğu +x, güney +y. Karşıt tuşlar birbirini götürür.
		frame.move_x = _axis(controls.left, controls.right)
		frame.move_y = _axis(controls.up, controls.down)
