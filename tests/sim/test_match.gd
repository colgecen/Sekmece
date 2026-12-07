extends GutTest
## S-ROUND-2: hedefe ilk ulaşan kazanır, hedef 1-1000.


func _match(players: int, target: int) -> MatchState:
	return MatchState.new(Config.load_default(), players, target)


func test_first_to_the_target_wins() -> void:
	var game := _match(3, 3)
	for winner: int in [0, 1, 1, -1, 0]:
		game.record_round(winner)
		assert_false(game.is_over())
	game.record_round(1)
	assert_true(game.is_over())
	assert_eq(game.winner, 1)
	assert_eq(game.scores, PackedInt32Array([2, 3, 0]))
	assert_eq(game.rounds_played, 6)


func test_draws_give_no_points() -> void:
	var game := _match(2, 1)
	for i in 50:
		game.record_round(-1)
	assert_eq(game.scores, PackedInt32Array([0, 0]))
	assert_false(game.is_over())


func test_nothing_changes_after_the_match_is_over() -> void:
	var game := _match(2, 1)
	game.record_round(0)
	game.record_round(1)
	assert_eq(game.winner, 0)
	assert_eq(game.scores, PackedInt32Array([1, 0]))


func test_target_is_limited_to_1_and_1000() -> void:
	assert_eq(_match(2, 0).target, 1)
	assert_eq(_match(2, 5000).target, 1000)
	var longest := _match(2, 1000)
	for i in 999:
		longest.record_round(0)
	assert_false(longest.is_over())
	longest.record_round(0)
	assert_true(longest.is_over())
