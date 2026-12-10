class_name WeaponColors
extends RefCounted
## Alınan silahın adı: içi silaha özel, kenarı temaya göre (koyu temada beyaz, açık temada
## siyah). İç renkler kenarla en az 4.5:1 kontrastlıdır: beyaz kenarda koyu, siyah kenarda parlak.

## Weapon.Kind sırasıyla: [koyu tema, açık tema].
const FILLS: Array[Array] = [
	[Color("#222222"), Color("#DDDDDD")],
	[Color("#B00020"), Color("#FF6B6B")],
	[Color("#8A4B00"), Color("#FFB020")],
	[Color("#6A1B9A"), Color("#D9A0FF")],
	[Color("#0B6B2E"), Color("#4CE07A")],
	[Color("#0D47A1"), Color("#6FB7FF")],
	[Color("#00696B"), Color("#3FE0D8")],
	[Color("#A8006E"), Color("#FF7AD9")],
]


static func fill(kind: int) -> Color:
	return FILLS[kind][1 if Tokens.light else 0]


static func outline() -> Color:
	return Color.BLACK if Tokens.light else Color.WHITE
