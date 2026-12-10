extends GutTest
## U-CTL-1: çakışma algılama (aynı oyuncu, oyuncular arası, mod kapsamı) ve değiş tokuş.

const CLASSIC := PlayerControls.Mode.CLASSIC
const DIRECTION := PlayerControls.Mode.DIRECTION


func _players(count: int = 4) -> Array[PlayerControls]:
	var list: Array[PlayerControls] = []
	for i in count:
		list.append(PlayerControls.defaults(i))
	return list


func _text(players: Array[PlayerControls], player: int, action: String, slot: int = 0) -> String:
	var controls := players[player]
	return Binding.to_text(controls.get_binding(controls.mode, action, slot))


## Birbirinden bağımsız denetim: etkin atamalarda iki kez geçen kimlik sayısı.
func _duplicates(players: Array[PlayerControls]) -> int:
	var seen := {}
	var duplicates := 0
	for controls in players:
		for action in PlayerControls.actions(controls.mode):
			for slot in PlayerControls.SLOTS:
				var id := controls.get_binding(controls.mode, action, slot)
				if id == Binding.NONE:
					continue
				if seen.has(id):
					duplicates += 1
				seen[id] = true
	return duplicates


func test_defaults_have_no_conflicts() -> void:
	assert_eq(_duplicates(_players()), 0)
	assert_eq(BindingEditor.all_conflicts(_players()).size(), 0)


func test_conflict_within_the_same_player_changes_nothing() -> void:
	var players := _players()
	var result := BindingEditor.assign(players, 0, CLASSIC, "fire", 0, Binding.key(KEY_W))
	assert_eq(result.status, BindingEditor.Status.CONFLICT)
	assert_eq(result.conflicts.size(), 1)
	assert_eq([result.conflicts[0].player, result.conflicts[0].action], [0, "forward"])
	assert_eq(_text(players, 0, "fire"), "key:Q", "sessizce üstüne yazılmaz")
	assert_eq(_text(players, 0, "forward"), "key:W")


func test_conflict_between_players_is_detected() -> void:
	var players := _players()
	var result := BindingEditor.assign(players, 0, CLASSIC, "fire", 1, Binding.key(KEY_UP))
	assert_eq(result.status, BindingEditor.Status.CONFLICT)
	assert_eq([result.conflicts[0].player, result.conflicts[0].action], [1, "forward"])


func test_same_key_in_another_mode_of_the_same_player_is_not_a_conflict() -> void:
	var players := _players()
	# P1 klasik modda; yön modunun "ateş"ine W vermek klasikteki W ile çakışmaz,
	# ama yön modunun kendi "kuzey"i ile çakışır.
	var other_mode := BindingEditor.assign(players, 0, DIRECTION, "fire", 0, Binding.key(KEY_SPACE))
	assert_eq(other_mode.status, BindingEditor.Status.OK)
	var inside := BindingEditor.assign(players, 0, DIRECTION, "fire", 0, Binding.key(KEY_W))
	assert_eq(inside.status, BindingEditor.Status.CONFLICT)
	assert_eq(inside.conflicts[0].action, "north")


func test_other_players_inactive_modes_do_not_conflict() -> void:
	var players := _players()
	players[1].set_binding(DIRECTION, "fire", 0, Binding.key(KEY_SPACE))
	var result := BindingEditor.assign(players, 0, CLASSIC, "fire", 0, Binding.key(KEY_SPACE))
	assert_eq(result.status, BindingEditor.Status.OK, "P2 klasik modda: boşluk boşta")
	# P2 yön moduna geçerse çakışma görünür hale gelir ve raporlanır.
	players[1].mode = DIRECTION
	assert_eq(BindingEditor.all_conflicts(players).size(), 1)


func test_swap_gives_the_old_binding_to_the_holder() -> void:
	var players := _players()
	BindingEditor.swap(players, 0, CLASSIC, "fire", 0, Binding.key(KEY_W))
	assert_eq(_text(players, 0, "fire"), "key:W")
	assert_eq(_text(players, 0, "forward"), "key:Q")
	BindingEditor.swap(players, 0, CLASSIC, "fire", 0, Binding.key(KEY_UP))
	assert_eq(_text(players, 0, "fire"), "key:Up")
	assert_eq(_text(players, 1, "forward"), "key:W", "oyuncular arası da takas")
	assert_eq(_duplicates(players), 0)


func test_assigning_a_free_key_and_the_same_key_again_is_fine() -> void:
	var players := _players()
	var id := Binding.key(KEY_SPACE)
	assert_eq(
		BindingEditor.assign(players, 0, CLASSIC, "fire", 0, id).status, BindingEditor.Status.OK
	)
	assert_eq(
		BindingEditor.assign(players, 0, CLASSIC, "fire", 0, id).status, BindingEditor.Status.OK
	)
	var twice := BindingEditor.assign(players, 0, CLASSIC, "fire", 1, id)
	assert_eq(twice.status, BindingEditor.Status.CONFLICT, "aynı eylemin iki yuvası da çakışma")


func test_fixed_keys_cannot_be_assigned() -> void:
	var players := _players()
	for code: Key in [KEY_ESCAPE, KEY_F11, KEY_F3]:
		var id := Binding.key(code)
		var result := BindingEditor.assign(players, 0, CLASSIC, "fire", 0, id)
		assert_eq(result.status, BindingEditor.Status.RESERVED)
		assert_eq(
			BindingEditor.swap(players, 0, CLASSIC, "fire", 0, id), BindingEditor.Status.RESERVED
		)
	assert_eq(_text(players, 0, "fire"), "key:Q")


func test_clear_and_reset_to_defaults() -> void:
	var players := _players()
	BindingEditor.clear(players, 0, CLASSIC, "fire", 0)
	assert_eq(_text(players, 0, "fire"), "")
	# P2 boştaki W'yu alır (P1 klasikte W'yu bırakınca); P1 varsayılana (fare + WASD) dönünce
	# çakışma bildirilir.
	BindingEditor.clear(players, 0, CLASSIC, "forward", 0)
	BindingEditor.assign(players, 1, CLASSIC, "fire", 1, Binding.key(KEY_W))
	var conflicts := BindingEditor.reset_player(players, 0)
	assert_eq(players[0].mode, PlayerControls.Mode.MOUSE)
	assert_eq(Binding.to_text(players[0].get_binding(CLASSIC, "fire", 0)), "key:Q")
	assert_eq(_text(players, 0, "north"), "key:W")
	assert_eq(conflicts.size(), 1, "sıfırlama sessiz çift atama bırakmaz, bildirir")


func test_random_assigns_and_swaps_never_create_silent_duplicates() -> void:
	var rng := Pcg32.new(41)
	var keys: Array[Key] = [
		KEY_W, KEY_S, KEY_A, KEY_D, KEY_Q, KEY_E, KEY_R, KEY_UP, KEY_DOWN, KEY_SPACE, KEY_I, KEY_O
	]
	var players := _players()
	var swaps := 0
	for i in 3000:
		var player := rng.next_bounded(4)
		var mode := players[player].mode
		var actions := PlayerControls.actions(mode)
		var action := actions[rng.next_bounded(actions.size())]
		var slot := rng.next_bounded(2)
		var id := Binding.key(keys[rng.next_bounded(keys.size())])
		var result := BindingEditor.assign(players, player, mode, action, slot, id)
		if result.status == BindingEditor.Status.CONFLICT and rng.next_bounded(2) == 0:
			BindingEditor.swap(players, player, mode, action, slot, id)
			swaps += 1
		assert(_duplicates(players) == 0)
	assert_gt(swaps, 300)
	assert_eq(_duplicates(players), 0)
