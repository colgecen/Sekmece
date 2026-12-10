class_name InputRouter
extends RefCounted
## Klavye, fare ve oyun kolu olaylarını tank başına InputFrame'e çevirir (CONTROLS).
## Çekirdek yalnız InputFrame görür. i numaralı oyuncu i numaralı tankı sürer.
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
# Oyuncu başına: girdisi zorla bırakıldı, sıradaki örneklemede bildirilecek.
var _cancelled: PackedByteArray = PackedByteArray()
# Fare, hücre biriminde.
var _mouse_x: float = 0.0
var _mouse_y: float = 0.0
var _has_mouse: bool = false
# Fare oyuncusunun kolu da varsa nişanı en son oynatılan alır.
var _pad_aims: bool = false
var _maze: Maze
var _flow: FlowField = FlowField.new()
var _goal: Vector2i = Vector2i(-1, -1)
var _sticks: PadSticks = PadSticks.new()
# Oyuncu -> kol aygıtı (-1 yok).
var _pads: PackedInt32Array = PackedInt32Array()
# Çıkarılan aygıt -> o aygıtı kullanan oyuncu (geri takılınca ona döner).
var _remembered: Dictionary = {}
# Kolla nişan alan oyuncuların son nişanı (çubuk bırakılınca korunur).
var _pad_aim: PackedFloat64Array = PackedFloat64Array()


func _init(player_controls: Array[PlayerControls]) -> void:
	players = player_controls
	for i in players.size():
		frames.append(InputFrame.new())
		_pads.append(-1)
		_pad_aim.append(NAN)
		_cancelled.append(0)
	_choose_mouse_player()


## Fare konumu (hücre birimi); çeviriyi görünüm yapar.
func set_mouse(cell_x: float, cell_y: float) -> void:
	_mouse_x = cell_x
	_mouse_y = cell_y
	_has_mouse = true
	_pad_aims = false


## Yeni tur: "sağ tıkla git" yolu bu haritada hesaplanır, eski hedef ve nişan silinir.
func set_maze(maze: Maze) -> void:
	_maze = maze
	_goal = Vector2i(-1, -1)
	_pad_aim.fill(NAN)


## Oyunun başında takılı kolları dağıtır. Belirli aygıt isteyenler önce; kalan kollar
## "otomatik" oyuncuların sonuncularına sırayla (az kol varsa 1. oyuncu klavyede kalır).
func assign_pads(devices: PackedInt32Array) -> void:
	_pads.fill(-1)
	var free := devices.duplicate()
	var automatic: Array[int] = []
	for i in players.size():
		var wanted := players[i].gamepad
		if wanted >= 0 and free.has(wanted):
			_pads[i] = wanted
			free.remove_at(free.find(wanted))
		elif wanted == PlayerControls.PAD_AUTO:
			automatic.append(i)
	var count := mini(free.size(), automatic.size())
	for j in count:
		_pads[automatic[automatic.size() - count + j]] = free[j]
	_choose_mouse_player()


## Sonradan takılan kol; atandığı oyuncuyu döner (yoksa -1). Mevcut atamalar değişmez.
func pad_connected(device: int) -> int:
	var player := _pads.find(device)
	if player >= 0:
		return player
	var back: int = _remembered.get(device, -1)
	if back >= 0 and back < players.size() and _pads[back] < 0:
		player = back
	for i in players.size():
		if player < 0 and players[i].gamepad == device and _pads[i] < 0:
			player = i
	for i in range(players.size() - 1, -1, -1):
		if player < 0 and players[i].gamepad == PlayerControls.PAD_AUTO and _pads[i] < 0:
			player = i
	if player >= 0:
		_pads[player] = device
		_remembered.erase(device)
		_choose_mouse_player()
	return player


## Çıkarılan kol; onu kullanan oyuncuyu döner (yoksa -1). Aygıtın basılı girdileri bırakılır.
func pad_disconnected(device: int) -> int:
	_sticks.forget(device)
	for id: int in _held.keys() + _tapped.keys():
		if Binding.device_of(id) == device:
			_held.erase(id)
			_tapped.erase(id)
	var player := _pads.find(device)
	if player >= 0:
		_pads[player] = -1
		_remembered[device] = player
		_cancelled[player] = 1
		_pad_aim[player] = NAN
		_choose_mouse_player()
	return player


## Maç sırasında değişen ayarlar. Kollar yalnız kol ayarı değiştiyse yeniden dağıtılır.
func set_players(player_controls: Array[PlayerControls]) -> void:
	var reassign := false
	for i in players.size():
		reassign = reassign or players[i].gamepad != player_controls[i].gamepad
		players[i] = player_controls[i]
	if reassign:
		var devices := PackedInt32Array()
		for device in _pads:
			if device >= 0:
				devices.append(device)
		assign_pads(devices)
	_choose_mouse_player()


## Kullanılırken çıkarılmış ve henüz dönmemiş kol var mı.
func has_lost_pads() -> bool:
	return not _remembered.is_empty()


func pad_of(player: int) -> int:
	return _pads[player]


func handle_event(event: InputEvent) -> void:
	if event is InputEventKey:
		_handle_key(event)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		_set_code(Binding.mouse(button.button_index), button.pressed)
		if button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
			_set_goal()
	elif event is InputEventJoypadButton:
		var pad := event as InputEventJoypadButton
		_set_code(Binding.pad_button(pad.device, pad.button_index), pad.pressed)
	elif event is InputEventJoypadMotion:
		_handle_motion(event)


## Basılı her şeyi bırak (pencere odağı kaybında tuş takılı kalmasın).
func release_all() -> void:
	_held.clear()
	_tapped.clear()
	_sticks.clear()
	_cancelled.fill(1)


## Bu tick'in girdileri. Basış kenarları bir kez bildirilir.
## Fare modu nişanı ve yol takibi için tank konumları gerekir.
func sample(tanks: Array[TankState] = []) -> Array[InputFrame]:
	for i in players.size():
		_fill(i, frames[i])
		frames[i].cancel = _cancelled[i] != 0
		_cancelled[i] = 0
		if _pads[i] >= 0:
			_fill_pad(i, frames[i])
		if i == mouse_player and i < tanks.size() and not (_pads[i] >= 0 and _pad_aims):
			_fill_mouse(players[i], frames[i], tanks[i])
	_tapped.clear()
	return frames


func _handle_key(key: InputEventKey) -> void:
	if key.echo:
		return
	# Konum yalnız ayrım gereken tuşlarda (Shift vb.) doludur; iki biçimi de kaydet.
	_set_code(Binding.key(key.physical_keycode), key.pressed)
	if key.location != KEY_LOCATION_UNSPECIFIED:
		_set_code(Binding.key(key.physical_keycode, key.location), key.pressed)


## Eksenler de atanabilir: ölü bölgeyi aşınca bir kez "basıldı", dönünce "bırakıldı".
func _handle_motion(motion: InputEventJoypadMotion) -> void:
	_sticks.set_axis(motion.device, motion.axis, motion.axis_value)
	for direction: int in [-1, 1]:
		var id := Binding.pad_axis(motion.device, motion.axis, direction)
		var down := motion.axis_value * direction > PadSticks.DEADZONE
		if down != _held.has(id):
			_set_code(id, down)


func _set_code(code: int, pressed: bool) -> void:
	if pressed:
		_held[code] = true
		_tapped[code] = true
	else:
		_held.erase(code)


## Fare yalnız sahibinindir: diğer fare modu oyuncuları tıkları görmez.
func _ignores(player: int, id: int) -> bool:
	return (
		Binding.kind(id) == Binding.KIND_MOUSE
		and players[player].mode == PlayerControls.Mode.MOUSE
		and player != mouse_player
	)


## Eylemin iki yuvasından biri basılı mı (ya da bu tick'te basılıp bırakıldı mı).
func _is_down(player: int, action: String) -> bool:
	var controls := players[player]
	for slot in PlayerControls.SLOTS:
		var id := controls.get_binding(controls.mode, action, slot)
		if (_held.has(id) or _tapped.has(id)) and not _ignores(player, id):
			return true
	return false


func _was_pressed(player: int, action: String) -> bool:
	var controls := players[player]
	for slot in PlayerControls.SLOTS:
		var id := controls.get_binding(controls.mode, action, slot)
		if _tapped.has(id) and not _ignores(player, id):
			return true
	return false


func _axis(player: int, negative: String, positive: String) -> int:
	return int(_is_down(player, positive)) - int(_is_down(player, negative))


func _fill(player: int, frame: InputFrame) -> void:
	frame.fire = _is_down(player, "fire")
	frame.fire_pressed = _was_pressed(player, "fire")
	frame.turn = 0
	frame.thrust = 0
	frame.move_x = 0
	frame.move_y = 0
	frame.aim_angle = NAN
	if players[player].mode == PlayerControls.Mode.CLASSIC:
		frame.thrust = _axis(player, "back", "forward")
		frame.turn = _axis(player, "left", "right")
	else:
		# Ekran koordinatı: doğu +x, güney +y. Karşıt tuşlar birbirini götürür.
		frame.move_x = _axis(player, "west", "east")
		frame.move_y = _axis(player, "north", "south")


func _button_down(device: int, button: JoyButton) -> bool:
	var id := Binding.pad_button(device, button)
	return _held.has(id) or _tapped.has(id)


func _dpad(device: int, negative: JoyButton, positive: JoyButton) -> int:
	return int(_button_down(device, positive)) - int(_button_down(device, negative))


## Standart kol düzeni (A / sağ tetik ateş, D-pad, çubuklar); klavyeye ek olarak uygulanır.
func _fill_pad(player: int, frame: InputFrame) -> void:
	var device := _pads[player]
	var a := Binding.pad_button(device, JOY_BUTTON_A)
	var trigger := Binding.pad_axis(device, JOY_AXIS_TRIGGER_RIGHT, 1)
	frame.fire = frame.fire or _button_down(device, JOY_BUTTON_A) or _held.has(trigger)
	frame.fire = frame.fire or _tapped.has(trigger)
	frame.fire_pressed = frame.fire_pressed or _tapped.has(a) or _tapped.has(trigger)
	var pad_x := _dpad(device, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT)
	var pad_y := _dpad(device, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN)
	if players[player].mode == PlayerControls.Mode.CLASSIC:
		_fill_pad_classic(device, frame, pad_x, pad_y)
		return
	if pad_x == 0 and pad_y == 0:
		var heading := _sticks.angle(device, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		if not is_nan(heading):
			# En yakın 45 derecelik yön.
			var snapped := roundf(heading / (PI / 4.0)) * (PI / 4.0)
			pad_x = roundi(cos(snapped))
			pad_y = roundi(sin(snapped))
	if pad_x != 0 or pad_y != 0:
		frame.move_x = pad_x
		frame.move_y = pad_y
	if players[player].mode == PlayerControls.Mode.MOUSE:
		var aim := _sticks.angle(device, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		if not is_nan(aim):
			_pad_aim[player] = _quantise(aim)
			if player == mouse_player:
				_pad_aims = true
		frame.aim_angle = _pad_aim[player]


func _fill_pad_classic(device: int, frame: InputFrame, pad_x: int, pad_y: int) -> void:
	var turn := pad_x if pad_x != 0 else _sticks.step(device, JOY_AXIS_LEFT_X)
	var thrust := -(pad_y if pad_y != 0 else _sticks.step(device, JOY_AXIS_LEFT_Y))
	if turn != 0:
		frame.turn = turn
	if thrust != 0:
		frame.thrust = thrust


## 16 bite yuvarla: tekrar dosyası aynı değeri saklayabilsin.
func _quantise(angle: float) -> float:
	return roundf(angle / TAU * AIM_STEPS) * TAU / AIM_STEPS


func _choose_mouse_player() -> void:
	mouse_player = -1
	for i in players.size():
		if players[i].mode == PlayerControls.Mode.MOUSE and _pads[i] < 0:
			mouse_player = i
			return
	# Hepsinin kolu varsa: kolu kendiliğinden atanan fare oyuncusu fareyi de kullanır.
	for i in players.size():
		var automatic := players[i].gamepad == PlayerControls.PAD_AUTO
		if players[i].mode == PlayerControls.Mode.MOUSE and automatic:
			mouse_player = i
			return


func _fill_mouse(controls: PlayerControls, frame: InputFrame, tank: TankState) -> void:
	if _has_mouse:
		frame.aim_angle = _quantise(atan2(_mouse_y - tank.y, _mouse_x - tank.x))
	# Uzaktan füze yönetilirken tank donuktur: yol takibi yön tuşlarını ezmesin.
	var piloting := tank.weapon == Weapon.Kind.RC and tank.remote >= 0
	if controls.click_to_move and not piloting:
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
