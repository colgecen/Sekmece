class_name Tokens
extends RefCounted
## Tasarım belirteçleri: arayüzde renk ve boyut yalnız buradan gelir.

# Renkler temayla değişen sabitlerdir: sabit gibi okunsun diye adları büyük harfle kalır.
# gdlint: disable=class-variable-name,class-definitions-order
## Renkler temaya göre değişir; yalnız apply() ile atanır.
static var BG := Color("#121417")
static var SURFACE := Color("#1A1D21")
static var SURFACE_2 := Color("#22262B")
static var BORDER := Color("#2E333A")
static var TEXT := Color("#E6E8EB")
static var TEXT_MUTED := Color("#8B929B")
## Tek vurgu: seçili öğe, odak, ana düğme.
static var ACCENT := Color("#5EA1FF")
## Yalnız anlam renkleri (maç sonu).
static var WIN := Color("#4ADE80")
static var LOSE := Color("#F87171")
## Duvarlar için ayrı bir renk yoktur: ikincil metin rengi iki temada da net okunur.
static var WALL := Color("#8B929B")
static var light: bool = false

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
## Açık temada örtü daha yoğundur: arkadaki koyu duvarlar yazıya karışmasın.
const DIM_LIGHT: float = 0.8


## Koyu (varsayılan) ya da açık palet (UI §2).
static func apply(use_light: bool) -> void:
	light = use_light
	BG = Color("#F3F4F6" if use_light else "#121417")
	SURFACE = Color("#E8EAEE" if use_light else "#1A1D21")
	SURFACE_2 = Color("#FFFFFF" if use_light else "#22262B")
	BORDER = Color("#C3C8D0" if use_light else "#2E333A")
	TEXT = Color("#16181C" if use_light else "#E6E8EB")
	TEXT_MUTED = Color("#565E69" if use_light else "#8B929B")
	ACCENT = Color("#1A63CC" if use_light else "#5EA1FF")
	WIN = Color("#126C34" if use_light else "#4ADE80")
	LOSE = Color("#B91C1C" if use_light else "#F87171")
	WALL = TEXT_MUTED


## Duman: koyu temada açık gri, açık temada çok açık gri (koyu leke gibi durmasın).
static func smoke() -> Color:
	return Color("#B9BFC8") if light else Color("#8B929B")


## Panel arkasındaki örtü: koyu temada karartır, açık temada ağartır (koyu yazı okunur kalsın).
static func dim_color() -> Color:
	return Color(BG, DIM_LIGHT) if light else Color(0.0, 0.0, 0.0, DIM)


## WCAG göreli parlaklığı (0 siyah, 1 beyaz); renk kanalları doğrusallaştırılır.
static func relative_luminance(color: Color) -> float:
	var linear: Array[float] = []
	for channel in [color.r, color.g, color.b]:
		linear.append(
			channel / 12.92 if channel <= 0.04045 else pow((channel + 0.055) / 1.055, 2.4)
		)
	return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


## Zemin üstünde en okunur mürekkep: koyu zeminde beyaz, açık zeminde siyah (mermi, kıvılcım).
## Eşik, iki yönün kontrastının eşitlendiği parlaklıktır (yaklaşık 0.18).
static func ink_for(background: Color) -> Color:
	return Color.WHITE if relative_luminance(background) < 0.179 else Color.BLACK
