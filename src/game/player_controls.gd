class_name PlayerControls
extends RefCounted
## Bir yerel oyuncunun kontrol modu ve tuşları (CONTROLS §2-§3).
## Tuşlar fiziksel konumdur (physical_keycode): Türkçe Q klavyede de WASD yeri bozulmaz.
## Atama modeli ve kaydı T-040'ta gelir; burada yalnız varsayılanlar vardır.

enum Mode { CLASSIC, DIRECTION, MOUSE }

var mode: Mode = Mode.CLASSIC
## Yön modunda anında (true) ya da akıcı dönüş.
var instant_turn: bool = true
## Fare modunda hareket: tuşlar yerine sağ tıkla git.
var click_to_move: bool = false
## up/down: klasikte ileri/geri, yön modunda kuzey/güney.
var up: int = 0
var down: int = 0
var left: int = 0
var right: int = 0
var fire: int = 0


## Fare düğmesi kimliği (tuş kimlikleriyle çakışmaz).
static func mouse_code(button: MouseButton) -> int:
	return -int(button)


## Fiziksel tuş + konum (sağ/sol Shift ayrımı) için tek tam sayı kimliği.
static func code(key: Key, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> int:
	return int(key) | (int(location) << 32)


static func defaults(player_index: int) -> PlayerControls:
	var controls := PlayerControls.new()
	var keys: Array[int] = []
	match player_index:
		0:
			keys = [code(KEY_W), code(KEY_S), code(KEY_A), code(KEY_D), code(KEY_Q)]
		1:
			keys = [
				code(KEY_UP),
				code(KEY_DOWN),
				code(KEY_LEFT),
				code(KEY_RIGHT),
				code(KEY_SHIFT, KEY_LOCATION_RIGHT)
			]
		2:
			keys = [code(KEY_I), code(KEY_K), code(KEY_J), code(KEY_L), code(KEY_O)]
		_:
			keys = [code(KEY_KP_8), code(KEY_KP_5), code(KEY_KP_4), code(KEY_KP_6), code(KEY_KP_0)]
	controls.up = keys[0]
	controls.down = keys[1]
	controls.left = keys[2]
	controls.right = keys[3]
	controls.fire = keys[4]
	return controls
