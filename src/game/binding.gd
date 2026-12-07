class_name Binding
extends RefCounted
## Tek bir girdi ataması: klavye tuşu, fare düğmesi, kol düğmesi ya da kol ekseni.
## Bellekte tek tam sayıdır (hızlı eşleşme), dosyada metindir (CONTROLS §4):
##   key:<fiziksel tuş adı>[:left|:right]   mouse:<düğme>   pad:<aygıt>:b<düğme>|a<eksen>±

const NONE: int = 0
const MAX_DEVICE: int = 15

# Tür 56. bitten itibaren; alt alanlar aşağıdaki kaydırmalarla.
const KIND_SHIFT: int = 56
const KIND_KEY: int = 1
const KIND_MOUSE: int = 2
const KIND_PAD_BUTTON: int = 3
const KIND_PAD_AXIS: int = 4
const LOCATION_SHIFT: int = 32
const DEVICE_SHIFT: int = 24
const SIGN_SHIFT: int = 16
const LOCATION_NAMES: Dictionary = {KEY_LOCATION_LEFT: "left", KEY_LOCATION_RIGHT: "right"}


## Fiziksel tuş; `location` yalnız sağ/sol ayrımı istenen tuşlarda verilir.
static func key(code: Key, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> int:
	return (KIND_KEY << KIND_SHIFT) | (int(location) << LOCATION_SHIFT) | int(code)


static func mouse(button: MouseButton) -> int:
	return (KIND_MOUSE << KIND_SHIFT) | int(button)


static func pad_button(device: int, button: JoyButton) -> int:
	return (KIND_PAD_BUTTON << KIND_SHIFT) | (device << DEVICE_SHIFT) | int(button)


## `direction` +1 ya da -1: eksenin hangi yönü.
static func pad_axis(device: int, axis: JoyAxis, direction: int) -> int:
	var negative := 1 if direction < 0 else 0
	return (
		(KIND_PAD_AXIS << KIND_SHIFT)
		| (device << DEVICE_SHIFT)
		| (negative << SIGN_SHIFT)
		| int(axis)
	)


static func kind(id: int) -> int:
	return id >> KIND_SHIFT


## Kol atamasının aygıtı; diğer türlerde -1.
static func device_of(id: int) -> int:
	if kind(id) != KIND_PAD_BUTTON and kind(id) != KIND_PAD_AXIS:
		return -1
	return (id >> DEVICE_SHIFT) & 0xFF


static func to_text(id: int) -> String:
	match kind(id):
		KIND_KEY:
			var text := "key:" + OS.get_keycode_string(id & 0xFFFFFFFF)
			var location := (id >> LOCATION_SHIFT) & 0xFF
			if LOCATION_NAMES.has(location):
				text += ":" + LOCATION_NAMES[location]
			return text
		KIND_MOUSE:
			return "mouse:%d" % (id & 0xFFFF)
		KIND_PAD_BUTTON:
			return "pad:%d:b%d" % [device_of(id), id & 0xFFFF]
		KIND_PAD_AXIS:
			var sign_text := "-" if (id >> SIGN_SHIFT) & 1 == 1 else "+"
			return "pad:%d:a%d%s" % [device_of(id), id & 0xFFFF, sign_text]
	return ""


## Tanınmayan metinde NONE döner.
static func from_text(text: String) -> int:
	var parts := text.split(":")
	if parts.size() < 2:
		return NONE
	match parts[0]:
		"key":
			return _key_from(parts)
		"mouse":
			if parts.size() == 2 and parts[1].is_valid_int() and parts[1].to_int() > 0:
				return mouse(parts[1].to_int())
		"pad":
			return _pad_from(parts)
	return NONE


static func _key_from(parts: PackedStringArray) -> int:
	var code := OS.find_keycode_from_string(parts[1]) if parts[1] != "" else KEY_NONE
	if code == KEY_NONE or parts.size() > 3:
		return NONE
	if parts.size() == 2:
		return key(code)
	var location: Variant = LOCATION_NAMES.find_key(parts[2])
	return NONE if location == null else key(code, location)


static func _pad_from(parts: PackedStringArray) -> int:
	if parts.size() != 3 or not parts[1].is_valid_int() or parts[2].length() < 2:
		return NONE
	var device := parts[1].to_int()
	if device < 0 or device > MAX_DEVICE:
		return NONE
	var body := parts[2].substr(1)
	if parts[2][0] == "b" and body.is_valid_int() and body.to_int() >= 0:
		return pad_button(device, body.to_int())
	if parts[2][0] == "a" and (body.ends_with("+") or body.ends_with("-")):
		var axis := body.left(-1)
		if axis.is_valid_int() and axis.to_int() >= 0:
			return pad_axis(device, axis.to_int(), -1 if body.ends_with("-") else 1)
	return NONE
