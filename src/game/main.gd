extends Node
## Boş ana sahnenin giriş noktası. Sabit adım sürücüsü T-033'te `game_root.gd` olarak gelir.


func _ready() -> void:
	# Düşük girdi gecikmesi: olaylar birikmeden, geldikleri anda işlenir (PHYSICS §2).
	Input.use_accumulated_input = false
