class_name WeaponTestBase
extends TankTestBase
## Silah testleri: açık kutuda oyun kurma, silah verme ve girdi yardımcıları.


func _arena(size: Vector2i = Vector2i(20, 20), walls: Array = []) -> Simulation:
	var sim := Simulation.new(_config(), _box(size, walls), 1)
	# Testte kutular kendiliğinden doğmasın.
	sim.pickups.kinds = PackedInt32Array()
	return sim


func _frames(sim: Simulation) -> Array[InputFrame]:
	var frames: Array[InputFrame] = []
	for i in sim.tanks.size():
		frames.append(InputFrame.new())
	return frames


## Ateş tuşuna bu tick'te basılır (ve basılı kalır).
func _pull(frames: Array[InputFrame], index: int) -> void:
	frames[index].fire = true
	frames[index].fire_pressed = true


## Tuş basılı kalır (yeni basış değil).
func _hold(frames: Array[InputFrame], index: int) -> void:
	frames[index].fire = true
	frames[index].fire_pressed = false


func _release(frames: Array[InputFrame], index: int) -> void:
	frames[index].fire = false
	frames[index].fire_pressed = false


func _run(sim: Simulation, frames: Array[InputFrame], ticks: int) -> void:
	for tick in ticks:
		sim.step(frames)
		for frame in frames:
			frame.fire_pressed = false


func _count_events(sim: Simulation, type: int) -> int:
	var count := 0
	for e in sim.events.count:
		if sim.events.type[e] == type:
			count += 1
	return count
