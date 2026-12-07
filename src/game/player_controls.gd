class_name PlayerControls
extends RefCounted
## Bir yerel oyuncunun kontrol modu ve atamaları (CONTROLS §2-§4).
## Her modun ataması ayrı saklanır: mod değiştirince önceki atamalar geri gelir.
## Her eylemin iki yuvası vardır (birincil, ikincil).

enum Mode { CLASSIC, DIRECTION, MOUSE }

const SLOTS: int = 2
## `gamepad` değerleri: kendiliğinden atanır / hiç kol kullanmaz; >= 0 belirli aygıt.
const PAD_AUTO: int = -2
const PAD_NONE: int = -1
const CLASSIC_ACTIONS: PackedStringArray = ["forward", "back", "left", "right", "fire"]
const COMPASS_ACTIONS: PackedStringArray = ["north", "south", "east", "west", "fire"]

var mode: Mode = Mode.CLASSIC
## Yön modunda anında (true) ya da akıcı dönüş.
var instant_turn: bool = true
## Fare modunda hareket: tuşlar yerine sağ tıkla git.
var click_to_move: bool = false
var gamepad: int = PAD_AUTO

# Mod -> eylem adı -> [birincil, ikincil] atama kimlikleri.
var _bindings: Dictionary = {}


func _init() -> void:
	for each: Mode in Mode.values():
		_bindings[each] = {}
		for action in actions(each):
			var slots := PackedInt64Array()
			slots.resize(SLOTS)
			_bindings[each][action] = slots


static func actions(for_mode: Mode) -> PackedStringArray:
	return CLASSIC_ACTIONS if for_mode == Mode.CLASSIC else COMPASS_ACTIONS


func get_binding(for_mode: Mode, action: String, slot: int) -> int:
	return _bindings[for_mode][action][slot]


func set_binding(for_mode: Mode, action: String, slot: int, id: int) -> void:
	var slots: PackedInt64Array = _bindings[for_mode][action]
	slots[slot] = id
	_bindings[for_mode][action] = slots


## CONTROLS §3: yön ve fare modu aynı fiziksel tuşları pusula yönü olarak kullanır.
static func defaults(player_index: int) -> PlayerControls:
	var keys: Array[int] = []
	match player_index:
		0:
			keys = _keys([KEY_W, KEY_S, KEY_A, KEY_D, KEY_Q])
		1:
			keys = _keys([KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT])
			keys.append(Binding.key(KEY_SHIFT, KEY_LOCATION_RIGHT))
		2:
			keys = _keys([KEY_I, KEY_K, KEY_J, KEY_L, KEY_O])
		_:
			keys = _keys([KEY_KP_8, KEY_KP_5, KEY_KP_4, KEY_KP_6, KEY_KP_0])
	var controls := PlayerControls.new()
	var classic: Array[int] = [keys[0], keys[1], keys[2], keys[3], keys[4]]
	# kuzey, güney, doğu, batı, ateş
	var compass: Array[int] = [keys[0], keys[1], keys[3], keys[2], keys[4]]
	for i in CLASSIC_ACTIONS.size():
		controls.set_binding(Mode.CLASSIC, CLASSIC_ACTIONS[i], 0, classic[i])
		controls.set_binding(Mode.DIRECTION, COMPASS_ACTIONS[i], 0, compass[i])
		controls.set_binding(Mode.MOUSE, COMPASS_ACTIONS[i], 0, compass[i])
	controls.set_binding(Mode.MOUSE, "fire", 0, Binding.mouse(MOUSE_BUTTON_LEFT))
	return controls


static func _keys(codes: Array) -> Array[int]:
	var ids: Array[int] = []
	for code: Key in codes:
		ids.append(Binding.key(code))
	return ids
