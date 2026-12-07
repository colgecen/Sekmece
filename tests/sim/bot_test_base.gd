class_name BotTestBase
extends WeaponTestBase
## Bot testleri: bot sürülen tanklarla oyun kurma ve koşturma.


func _squad(sim: Simulation, seats: Array, difficulties: Array, seed_value: int = 1) -> BotSquad:
	return BotSquad.new(
		_config(), sim.walls, seed_value, PackedInt32Array(seats), PackedStringArray(difficulties)
	)


## Botlar girdi üretir, sim ilerler. `until` true dönerse durur; geçen tick sayısını döner.
func _play(
	sim: Simulation, squad: BotSquad, frames: Array[InputFrame], ticks: int, until: Callable
) -> int:
	for tick in ticks:
		squad.update(sim, frames)
		sim.step(frames)
		if until.call():
			return tick + 1
	return ticks


## Rastgele haritada `count` tanklı oyun.
func _duel(size: Vector2i, map_seed: int, count: int = 2, crates: bool = false) -> Simulation:
	var sim := Simulation.new(_config(), _map(size, map_seed), map_seed)
	if not crates:
		sim.pickups.kinds = PackedInt32Array()
	Spawner.place_tanks(sim, count, _config())
	return sim
