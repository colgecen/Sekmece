class_name InputFrame
extends RefCounted
## Bir tankın bir tick'lik girdisi (CONTROLS §1). Klavye, fare, kol ve bot hep buna çevrilir.

## Yön ve fare modu: doğu +1, batı -1.
var move_x: int = 0
## Yön ve fare modu: güney +1, kuzey -1 (ekran koordinatı).
var move_y: int = 0
## Klasik mod: sol -1, sağ +1.
var turn: int = 0
## Klasik mod: geri -1, ileri +1.
var thrust: int = 0
## Ateş tuşu basılı.
var fire: bool = false
## Ateş tuşuna bu tick'te yeni basıldı.
var fire_pressed: bool = false
## Fare modu nişan açısı (radyan); NAN = yok.
var aim_angle: float = NAN
## Girdi oyuncunun isteği dışında bırakıldı (duraklama, odak kaybı, kol çıkması).
var cancel: bool = false
