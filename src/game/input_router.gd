class_name InputRouter
extends RefCounted
## Klavye ve fare olaylarını tank başına InputFrame'e çevirir (CONTROLS). Çekirdek yalnız
## InputFrame görür. i numaralı oyuncu i numaralı tankı sürer.
## Olay tabanlıdır: bir kareden kısa vuruş da bir sonraki tick'e ulaşır.

const AIM_STEPS: float = 65536.0
## Yol takibinde hedef noktaya bu kadar yaklaşınca o eksende durulur (hücre).
const ARRIVE: float = 0.06

var players: Array[PlayerControls] = []
## Her tick yeniden doldurulan çerçeveler (oyuncu sırasıyla).
var frames: Array[InputFrame] = []

## Fareyi kullanan oyuncu (en çok bir kişi); yoksa -1.
var mouse_player: int = -1

var _held: Dictionary = {}
# Son örneklemeden beri basılanlar (bırakılmış olsalar da).
var _tapped: Dictionary = {}
# Fare, hücre biriminde.
var _mouse_x: float = 0.0
var _mouse_y: float = 0.0
var _has_mouse: bool = false
var _maze: Maze
var _flow: FlowField = FlowField.new()
var _goal: Vector2i = Vector2i(-1, -1)


func _init(player_controls: Array[PlayerControls]) -> void:
	players = player_controls
	for i in players.size():
		frames.append(InputFrame.new())
		if players[i].mode != PlayerControls.Mode.MOUSE:
			continue
		# Tek fare = tek oyuncu; sonrakiler yön moduna düşer.
		if mouse_player < 0:
			mouse_player = i
		else:
			players[i].mode = PlayerControls.Mode.DIRECTION


## Fare konumu (hücre birimi); çeviriyi görünüm yapar.
func set_mouse(cell_x: float, cell_y: float) -> void:
	_mouse_x = cell_x
	_mouse_y = cell_y
	_has_mouse = true


## Yeni tur: "sağ tıkla git" yolu bu haritada hesaplanır, eski hedef silinir.
func set_maze(maze: Maze) -> void:
	_maze = maze
	_goal = Vector2i(-1, -1)


func handle_event(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		_set_code(Binding.mouse(button.button_index), button.pressed)
		if button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
			_set_goal()
		return
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	# Konum yalnız ayrım gereken tuşlarda (Shift vb.) doludur; iki biçimi de kaydet.
	_set_code(Binding.key(key.physical_keycode), key.pressed)
	if key.location != KEY_LOCATION_UNSPECIFIED:
		_set_code(Binding.key(key.physical_keycode, key.location), key.pressed)


## Basılı her şeyi bırak (pencere odağı kaybında tuş takılı kalmasın).
func release_all() -> void:
	_held.clear()
	_tapped.clear()


## Bu tick'in girdileri. Basış kenarları bir kez bildirilir.
## Fare modu nişanı ve yol takibi için tank konumları gerekir.
func sample(tanks: Array[TankState] = []) -> Array[InputFrame]:
	for i in players.size():
		_fill(players[i], frames[i])
		if i == mouse_player and i < tanks.size():
			_fill_mouse(players[i], frames[i], tanks[i])
	_tapped.clear()
	return frames


func _set_code(code: int, pressed: bool) -> void:
	if pressed:
		_held[code] = true
		_tapped[code] = true
	else:
		_held.erase(code)


## Eylemin iki yuvasından biri basılı mı (ya da bu tick'te basılıp bırakıldı mı).
func _is_down(controls: PlayerControls, action: String) -> bool:
	for slot in PlayerControls.SLOTS:
		var id := controls.get_binding(controls.mode, action, slot)
		if _held.has(id) or _tapped.has(id):
			return true
	return false


func _was_pressed(controls: PlayerControls, action: String) -> bool:
	for slot in PlayerControls.SLOTS:
		if _tapped.has(controls.get_binding(controls.mode, action, slot)):
			return true
	return false


func _axis(controls: PlayerControls, negative: String, positive: String) -> int:
	return int(_is_down(controls, positive)) - int(_is_down(controls, negative))


func _fill(controls: PlayerControls, frame: InputFrame) -> void:
	frame.fire = _is_down(controls, "fire")
	frame.fire_pressed = _was_pressed(controls, "fire")
	frame.turn = 0
	frame.thrust = 0
	frame.move_x = 0
	frame.move_y = 0
	frame.aim_angle = NAN
	if controls.mode == PlayerControls.Mode.CLASSIC:
		frame.thrust = _axis(controls, "back", "forward")
		frame.turn = _axis(controls, "left", "right")
	else:
		# Ekran koordinatı: doğu +x, güney +y. Karşıt tuşlar birbirini götürür.
		frame.move_x = _axis(controls, "west", "east")
		frame.move_y = _axis(controls, "north", "south")


func _fill_mouse(controls: PlayerControls, frame: InputFrame, tank: TankState) -> void:
	if _has_mouse:
		var aim := atan2(_mouse_y - tank.y, _mouse_x - tank.x)
		# 16 bite yuvarla: tekrar dosyası aynı değeri saklayabilsin.
		frame.aim_angle = roundf(aim / TAU * AIM_STEPS) * TAU / AIM_STEPS
	if controls.click_to_move:
		_follow_path(frame, tank)


func _set_goal() -> void:
	if _maze == null or not _has_mouse:
		return
	if mouse_player < 0 or not players[mouse_player].click_to_move:
		return
	_goal = Vector2i(floori(_mouse_x), floori(_mouse_y)).clamp(
		Vector2i.ZERO, Vector2i(_maze.width - 1, _maze.height - 1)
	)
	_flow.build(_maze, _goal)


## Hedefe giden bir sonraki hücre merkezine doğru 8 yönlü hareket üretir.
func _follow_path(frame: InputFrame, tank: TankState) -> void:
	frame.move_x = 0
	frame.move_y = 0
	if _goal.x < 0:
		return
	var cell := Vector2i(floori(tank.x), floori(tank.y))
	var next := _flow.next_cell(cell)
	var dx := next.x + 0.5 - tank.x
	var dy := next.y + 0.5 - tank.y
	if cell == _goal and absf(dx) <= ARRIVE and absf(dy) <= ARRIVE:
		_goal = Vector2i(-1, -1)
		return
	frame.move_x = int(signf(dx)) if absf(dx) > ARRIVE else 0
	frame.move_y = int(signf(dy)) if absf(dy) > ARRIVE else 0
