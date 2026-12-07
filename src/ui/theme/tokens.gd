class_name Tokens
extends RefCounted
## Tasarım belirteçleri (docs/UI.md §2). Şimdilik yalnız harita çiziminin kullandıkları;
## kalanı T-050'de buraya eklenir.

const BG := Color("#121417")
const TEXT := Color("#E6E8EB")
const TEXT_MUTED := Color("#8B929B")
## Duvarlar için ayrı bir renk yoktur: ikincil metin rengi koyu zeminde net okunur.
const WALL := TEXT_MUTED
const SPACE_S: float = 8.0
const SPACE_M: float = 16.0
const SPACE_L: float = 24.0
const SURFACE := Color("#1A1D21")
const BORDER := Color("#2E333A")
const RADIUS: int = 4
## Oyun içi skor şeridinin yüksekliği (px).
const HUD_HEIGHT: float = 32.0
