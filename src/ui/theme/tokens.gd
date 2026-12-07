class_name Tokens
extends RefCounted
## Tasarım belirteçleri (docs/UI.md §2). Arayüzde renk ve boyut yalnız buradan gelir.

const BG := Color("#121417")
const SURFACE := Color("#1A1D21")
const SURFACE_2 := Color("#22262B")
const BORDER := Color("#2E333A")
const TEXT := Color("#E6E8EB")
const TEXT_MUTED := Color("#8B929B")
## Tek vurgu: seçili öğe, odak, ana düğme.
const ACCENT := Color("#5EA1FF")
## Yalnız anlam renkleri (maç sonu).
const WIN := Color("#4ADE80")
const LOSE := Color("#F87171")
## Duvarlar için ayrı bir renk yoktur: ikincil metin rengi koyu zeminde net okunur.
const WALL := TEXT_MUTED

const RADIUS: int = 4
const BORDER_W: int = 1
const FOCUS_W: int = 2
## Menü satırının sol kenarındaki seçim çubuğu.
const MARK_W: int = 3
const SPACE_S: float = 8.0
const SPACE_M: float = 16.0
const SPACE_L: float = 24.0
const SPACE_XL: float = 32.0
const CONTROL_HEIGHT: float = 40.0
## Oyun içi skor şeridinin yüksekliği.
const HUD_HEIGHT: float = 32.0

const FONT_SMALL: int = 14
const FONT_BODY: int = 16
const FONT_HEADING: int = 20
const FONT_TITLE: int = 32
const FONT_SCORE: int = 64

## Maç sonu ve duraklatma arkasındaki karartma.
const DIM: float = 0.55
