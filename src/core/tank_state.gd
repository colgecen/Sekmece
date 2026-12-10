class_name TankState
extends RefCounted
## Bir tankın durumu. Konum hücre birimi, açı radyan; hepsi 64-bit.

var x: float = 0.0
var y: float = 0.0
var angle: float = 0.0
## Kule yönü; klasik ve yön modunda gövdeyle aynıdır.
var turret_angle: float = 0.0
## Son tick'te gerçekleşen (duvar çözümü sonrası) hız.
var vx: float = 0.0
var vy: float = 0.0
## Tick başı pozu: çizimde ara değerleme ve mermi isabeti için.
var prev_x: float = 0.0
var prev_y: float = 0.0
var prev_angle: float = 0.0
var prev_turret_angle: float = 0.0
var alive: bool = true
## Yön modunda anında (true) ya da akıcı dönüş; klasik modda etkisizdir.
var instant_turn: bool = true
## Yeni atışa kalan tick.
var cooldown: int = 0
## Taşınan silah (Weapon.Kind).
var weapon: int = Weapon.Kind.NONE
## Lazer nişanı: tuş basılı, bırakınca ateşlenecek.
var charging: bool = false
## Silahın kalan atışı (makineli tüfek).
var ammo: int = 0
## Hareket hızı çarpanı (ateş ederken yavaşlayan silah).
var speed_scale: float = 1.0
## Uzaktan füze yönetirken tank donar: ne yürür ne döner.
var frozen: bool = false
## Kalkanın kalan tick'i; >0 iken tank ölmez, mermiler halkadan yansır.
var shield_ticks: int = 0
## Matkabın kalan tick'i; >0 iken namlu ucundaki çubuk duvarlardan geçer.
var drill_ticks: int = 0
## Antrenman: hiçbir şey öldüremez, mermiler içinden geçer.
var immortal: bool = false
## Elde tutulan silahın havadaki nesnesi (ikinci basışla patlatılır); yoksa -1.
var remote: int = -1


func place(at_x: float, at_y: float, facing: float) -> void:
	x = at_x
	y = at_y
	angle = wrapf(facing, -PI, PI)
	turret_angle = angle
	vx = 0.0
	vy = 0.0
	save_pose()


func save_pose() -> void:
	prev_x = x
	prev_y = y
	prev_angle = angle
	prev_turret_angle = turret_angle


## Konum ve açıyı tick başına döndürür (çözülemeyen sıkışmada).
func revert_pose() -> void:
	x = prev_x
	y = prev_y
	angle = prev_angle
	turret_angle = prev_turret_angle
