class_name TankPalette
extends RefCounted
## 12 hazır tank rengi (TANKS §2) ve varsayılan atama sırası.

const COLORS: Array[Color] = [
	Color("#E5484D"),
	Color("#F28C28"),
	Color("#F0E442"),
	Color("#8BC34A"),
	Color("#009E73"),
	Color("#2EC4B6"),
	Color("#56B4E9"),
	Color("#3B82F6"),
	Color("#7C5CFF"),
	Color("#CC79A7"),
	Color("#E5E7EB"),
	Color("#8A8F98"),
]
## P1 mavi, P2 kırmızı, P3 yeşil, P4 sarı; kalanlar palet sırasıyla.
const DEFAULT_ORDER: Array[int] = [7, 0, 4, 2, 1, 3, 5, 6, 8, 9, 10, 11]


static func default_for(tank_index: int) -> Color:
	return COLORS[DEFAULT_ORDER[tank_index % DEFAULT_ORDER.size()]]
