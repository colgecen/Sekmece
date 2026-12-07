class_name EventQueue
extends RefCounted
## Çekirdeğin ürettiği olaylar (ses ve efekt katmanı tüketir). Önceden ayrılmış dizilerdir:
## tick içinde bellek ayrılmaz. Kapasite dolarsa yeni olay sayılır ama saklanmaz.

enum Type { BOUNCE, FIRE, DEATH, PICKUP_SPAWN, PICKUP, LASER, EXPLOSION }

const CAPACITY: int = 512

var count: int = 0
var dropped: int = 0
var type: PackedInt32Array = PackedInt32Array()
var x: PackedFloat64Array = PackedFloat64Array()
var y: PackedFloat64Array = PackedFloat64Array()
## BOUNCE: duvar (kalkanda -1). FIRE / LASER: atan tank. DEATH: ölen tank. PICKUP: alan tank.
var a: PackedInt32Array = PackedInt32Array()
## BOUNCE ve DEATH: merminin sahibi. PICKUP: silah (Weapon.Kind). EXPLOSION: Specials.Type
## (a sahibidir). Diğerlerinde -1.
var b: PackedInt32Array = PackedInt32Array()
## BOUNCE: merminin kimliği (iz sekme noktasından kırılsın). Diğerlerinde -1.
var c: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	type.resize(CAPACITY)
	x.resize(CAPACITY)
	y.resize(CAPACITY)
	a.resize(CAPACITY)
	b.resize(CAPACITY)
	c.resize(CAPACITY)


func push(
	event_type: int, at_x: float, at_y: float, first: int, second: int, third: int = -1
) -> void:
	if count >= CAPACITY:
		dropped += 1
		return
	type[count] = event_type
	x[count] = at_x
	y[count] = at_y
	a[count] = first
	b[count] = second
	c[count] = third
	count += 1


func clear() -> void:
	count = 0
