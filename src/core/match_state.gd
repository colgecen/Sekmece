class_name MatchState
extends RefCounted
## Maç skoru (SPEC §4): tur kazanan +1 puan, hedef tur sayısına ilk ulaşan maçı kazanır.

var target: int = 1
var scores: PackedInt32Array = PackedInt32Array()
var rounds_played: int = 0
## Maçı kazanan tank; maç sürüyorsa -1.
var winner: int = -1


func _init(config: Config, player_count: int, target_rounds: int) -> void:
	target = clampi(
		target_rounds, config.get_int("round.target_min"), config.get_int("round.target_max")
	)
	scores.resize(player_count)


func is_over() -> bool:
	return winner >= 0


## `round_winner` -1 ise berabere. Maç bittikten sonrası sayılmaz.
func record_round(round_winner: int) -> void:
	if is_over():
		return
	rounds_played += 1
	if round_winner < 0:
		return
	scores[round_winner] += 1
	if scores[round_winner] >= target:
		winner = round_winner
