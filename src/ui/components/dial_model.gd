class_name DialModel
extends RefCounted
## Sayı çarkının aritmetiği (UI §5): 4 hane, her hane kendi içinde döner (elde yok),
## sonuç [minimum, maximum] aralığına sıkıştırılır.

const DIGITS: int = 4

var minimum: int = 1
var maximum: int = 1000
var value: int = 1:
	set(new_value):
		value = clampi(new_value, minimum, maximum)


func _init(low: int, high: int) -> void:
	minimum = low
	maximum = high
	value = low


## `index` 0 binler hanesidir.
func digit(index: int) -> int:
	@warning_ignore("integer_division")
	return (value / _weight(index)) % 10


func turn(index: int, direction: int) -> void:
	type(index, posmod(digit(index) + direction, 10))


func type(index: int, new_digit: int) -> void:
	value = value + (new_digit - digit(index)) * _weight(index)


## Değerle eşleşen hazır seçeneğin sırası; yoksa -1.
func matching_preset(presets: Array[int]) -> int:
	return presets.find(value)


func _weight(index: int) -> int:
	return int(pow(10, DIGITS - 1 - index))
