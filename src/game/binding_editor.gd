class_name BindingEditor
extends RefCounted
## Tuş atama kuralları (CONTROLS §4). Sessizce üstüne yazmak yoktur: çakışmada hiçbir şey
## değişmez; arayüz "Değiş tokuş / İptal" sorar.
##
## Kapsam: aynı oyuncunun aynı modundaki eylemler ve diğer oyuncuların **seçili** modları.
## Aynı oyuncunun farklı modlarında aynı tuş çakışma değildir.

enum Status { OK, CONFLICT, RESERVED }

## Sabit tuşlar atanamaz (CONTROLS §3).
const RESERVED_KEYS: Array[Key] = [KEY_ESCAPE, KEY_F11, KEY_F3]


class Slot:
	var player: int
	var mode: PlayerControls.Mode
	var action: String
	var slot: int

	func _init(p: int, m: PlayerControls.Mode, a: String, s: int) -> void:
		player = p
		mode = m
		action = a
		slot = s


class Result:
	var status: Status = Status.OK
	var conflicts: Array[Slot] = []


static func is_reserved(id: int) -> bool:
	# Kolda Start her zaman duraklatır.
	if Binding.kind(id) == Binding.KIND_PAD_BUTTON and id & 0xFFFF == JOY_BUTTON_START:
		return true
	for code in RESERVED_KEYS:
		if id == Binding.key(code):
			return true
	return false


## Atamayı yalnız çakışma yoksa uygular.
static func assign(
	players: Array[PlayerControls],
	player: int,
	mode: PlayerControls.Mode,
	action: String,
	slot: int,
	id: int
) -> Result:
	var result := Result.new()
	if is_reserved(id):
		result.status = Status.RESERVED
		return result
	result.conflicts = find_conflicts(players, Slot.new(player, mode, action, slot), id)
	if not result.conflicts.is_empty():
		result.status = Status.CONFLICT
		return result
	players[player].set_binding(mode, action, slot, id)
	return result


## Atar; atamayı tutan yuvaya hedefin eski atamasını verir (değiş tokuş).
static func swap(
	players: Array[PlayerControls],
	player: int,
	mode: PlayerControls.Mode,
	action: String,
	slot: int,
	id: int
) -> Status:
	if is_reserved(id):
		return Status.RESERVED
	var previous := players[player].get_binding(mode, action, slot)
	var holders := find_conflicts(players, Slot.new(player, mode, action, slot), id)
	players[player].set_binding(mode, action, slot, id)
	for i in holders.size():
		var holder := holders[i]
		# Birden çok tutan varsa (mod değişiminden kalma) eskisini yalnız biri alır.
		var give := previous if i == 0 else Binding.NONE
		players[holder.player].set_binding(holder.mode, holder.action, holder.slot, give)
	return Status.OK


static func clear(
	players: Array[PlayerControls],
	player: int,
	mode: PlayerControls.Mode,
	action: String,
	slot: int
) -> void:
	players[player].set_binding(mode, action, slot, Binding.NONE)


## `id`'yi `target` dışında tutan yuvalar (target'ın kapsamında).
static func find_conflicts(players: Array[PlayerControls], target: Slot, id: int) -> Array[Slot]:
	var found: Array[Slot] = []
	if id == Binding.NONE:
		return found
	for p in players.size():
		var mode := target.mode if p == target.player else players[p].mode
		for action in PlayerControls.actions(mode):
			for slot in PlayerControls.SLOTS:
				var itself := p == target.player and action == target.action and slot == target.slot
				if not itself and players[p].get_binding(mode, action, slot) == id:
					found.append(Slot.new(p, mode, action, slot))
	return found


## Seçili modlarda iki yerde birden kullanılan atamaların fazladan yuvaları
## (ör. mod değiştirince ortaya çıkanlar). Arayüz bunları uyarı olarak gösterir.
static func all_conflicts(players: Array[PlayerControls]) -> Array[Slot]:
	var seen := {}
	var found: Array[Slot] = []
	for p in players.size():
		var mode := players[p].mode
		for action in PlayerControls.actions(mode):
			for slot in PlayerControls.SLOTS:
				var id := players[p].get_binding(mode, action, slot)
				if id == Binding.NONE:
					continue
				if seen.has(id):
					found.append(Slot.new(p, mode, action, slot))
				seen[id] = true
	return found


## Oyuncunun tüm modlarını varsayılana döndürür; doğan çakışmaları döner.
static func reset_player(players: Array[PlayerControls], player: int) -> Array[Slot]:
	var fresh := PlayerControls.defaults(player)
	players[player].mode = Settings.default_mode(player)
	for mode: PlayerControls.Mode in PlayerControls.Mode.values():
		for action in PlayerControls.actions(mode):
			for slot in PlayerControls.SLOTS:
				players[player].set_binding(
					mode, action, slot, fresh.get_binding(mode, action, slot)
				)
	return all_conflicts(players)
