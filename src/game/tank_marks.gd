class_name TankMarks
extends RefCounted
## Tank numarası ve desen işaretlerinin ortak yardımcıları (TANKS §1, §2; erişilebilirlik).

## Rozet yazısının yüksekliği (hücre).
const DIGIT_HEIGHT: float = 0.09


## Zemin renginin üstünde en okunur yazı rengi.
static func ink_on(fill: Color) -> Color:
	return Tokens.ink_for(fill)
