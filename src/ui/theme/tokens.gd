class_name Tokens
extends RefCounted
## Tasarım belirteçleri (docs/UI.md §2). Şimdilik yalnız harita çiziminin kullandıkları;
## kalanı T-050'de buraya eklenir.

const BG := Color("#121417")
const TEXT := Color("#E6E8EB")
const TEXT_MUTED := Color("#8B929B")
## Duvarlar için ayrı bir renk yoktur: ikincil metin rengi koyu zeminde net okunur.
const WALL := TEXT_MUTED
const SPACE_L: float = 24.0
