class_name SeedCode
extends RefCounted
## Paylaşılabilir harita kodu: 40 bitlik tohum <-> 8 karakter Crockford base32 (SPEC §7).
## Çözerken büyük/küçük harf ayrımı yoktur; karıştırılan O → 0, I ve L → 1 sayılır.

const ALPHABET: String = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const LENGTH: int = 8
const MAX_VALUE: int = (1 << 40) - 1
const INVALID: int = -1


## Değerin alt 40 bitini kodlar.
static func encode(value: int) -> String:
	var rest := value & MAX_VALUE
	var code := ""
	for i in LENGTH:
		code = ALPHABET[rest & 31] + code
		rest >>= 5
	return code


## Geçersiz girişte INVALID döner.
static func decode(code: String) -> int:
	var text := code.strip_edges().to_upper()
	if text.length() != LENGTH:
		return INVALID
	var value := 0
	for i in LENGTH:
		var character := text[i]
		if character == "O":
			character = "0"
		elif character == "I" or character == "L":
			character = "1"
		var digit := ALPHABET.find(character)
		if digit < 0:
			return INVALID
		value = (value << 5) | digit
	return value
