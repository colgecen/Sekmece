class_name Spawner
extends RefCounted
## Tur başı yerleşimi (SPEC §4): tanklar hücre merkezlerine, birbirinden en az
## `tank.spawn_min_distance_cells` uzağa rastgele konur. Küçük haritada sığmazsa mesafe
## yarımşar azaltılır. Rastgelelik sim'in tohumlu üretecindendir.

const ATTEMPTS_PER_DISTANCE: int = 20
const DISTANCE_STEP: float = 0.5


static func place_tanks(sim: Simulation, count: int, config: Config) -> void:
	var cells := pick_cells(
		sim.walls.width,
		sim.walls.height,
		count,
		config.get_int("tank.spawn_min_distance_cells"),
		sim.rng
	)
	for cell in cells:
		sim.add_tank(cell.x + 0.5, cell.y + 0.5, sim.rng.next_float() * TAU)


static func pick_cells(
	width: int, height: int, count: int, min_distance: float, rng: Pcg32
) -> Array[Vector2i]:
	assert(count <= width * height, "haritada tank sayısından az hücre")
	var order: Array[Vector2i] = []
	for y in height:
		for x in width:
			order.append(Vector2i(x, y))
	var distance := min_distance
	while true:
		for attempt in ATTEMPTS_PER_DISTANCE:
			var picked := _greedy(order, count, distance, rng)
			if picked.size() == count:
				return picked
		distance = maxf(distance - DISTANCE_STEP, 0.0)
	return []


## Hücreleri karıştırıp uzaklık koşulunu sağlayanları sırayla alır.
static func _greedy(
	order: Array[Vector2i], count: int, distance: float, rng: Pcg32
) -> Array[Vector2i]:
	var picked: Array[Vector2i] = []
	for i in order.size():
		var j := i + rng.next_bounded(order.size() - i)
		var cell := order[j]
		order[j] = order[i]
		order[i] = cell
		var clear := true
		for other in picked:
			var d := cell - other
			if d.x * d.x + d.y * d.y < distance * distance:
				clear = false
				break
		if clear:
			picked.append(cell)
			if picked.size() == count:
				break
	return picked
