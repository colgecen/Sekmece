class_name Pcg32
extends RefCounted
## Tohumlu rastgele sayı üreteci (PCG-XSH-RR, 64-bit durum, 32-bit çıktı).
##
## Çekirdekte global rastgelelik yasaktır (PHYSICS §1): aynı tohum + aynı girdi = aynı sonuç.
## GDScript `int` 64-bit işaretlidir ve taşmada sarar, bu yüzden işaretsiz 64-bit
## çarpma/toplama birebir doğru çıkar. Yalnız sağa kaydırma aritmetiktir, bu yüzden
## mantıksal kaydırma için sonuç maskelenir.

const MULTIPLIER: int = 6364136223846793005
const DEFAULT_STREAM: int = 54
const MASK_32: int = 0xFFFFFFFF
# 64-bit değerin 18 bit mantıksal sağa kaydırılmasından kalan 46 bit.
const LOGICAL_MASK_18: int = 0x3FFFFFFFFFFF
# 2^53: float64 mantisinin tam kapsadığı en büyük tam sayı aralığı.
const FLOAT_SCALE: float = 1.0 / 9007199254740992.0

var _state: int = 0
var _inc: int = 0


func _init(seed_value: int = 0, stream: int = DEFAULT_STREAM) -> void:
	# Referans başlatma dizisi (pcg32_srandom_r).
	_state = 0
	_inc = (stream << 1) | 1
	next_u32()
	_state += seed_value
	next_u32()


## 0 .. 2^32-1 arası düzgün dağılmış tam sayı.
func next_u32() -> int:
	var old: int = _state
	_state = old * MULTIPLIER + _inc
	# `>>` aritmetiktir. old negatifken (üst bit 1) işaret genişlemesi 46..63. bitlere
	# 1 taşır, oysa 27..58. bitler kullanılır: bu yüzden ilk kaydırma maskelenir.
	var shifted: int = (old >> 18) & LOGICAL_MASK_18
	var xorshifted: int = ((shifted ^ old) >> 27) & MASK_32
	var rot: int = (old >> 59) & 31
	return ((xorshifted >> rot) | (xorshifted << ((-rot) & 31))) & MASK_32


## [0, 1) aralığında 53 bit duyarlıklı float.
func next_float() -> float:
	var high: int = next_u32() >> 5  # 27 bit
	var low: int = next_u32() >> 6  # 26 bit
	return float((high << 26) | low) * FLOAT_SCALE


## [0, bound) aralığında sapmasız tam sayı. `bound` 1 .. 2^32 olmalı.
func next_bounded(bound: int) -> int:
	assert(bound > 0 and bound <= MASK_32 + 1, "bound 1..2^32 olmalı: %d" % bound)
	# Modulo sapmasını önlemek için alttaki eksik bölgeyi reddet (PCG referans yöntemi).
	var threshold: int = (MASK_32 + 1 - bound) % bound
	while true:
		var r: int = next_u32()
		if r >= threshold:
			return r % bound
	return 0


## Durum özeti: `state_hash` için. Okumak durumu değiştirmez.
func get_state() -> int:
	return _state


func get_inc() -> int:
	return _inc
