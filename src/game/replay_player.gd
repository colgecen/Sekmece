class_name ReplayPlayer
extends RefCounted
## Kaydı tick tick oynatır: turu yeniden kurar ve kayıtlı girdileri çekirdeğe verir.

var replay: Replay
var sim: Simulation
## Oynatılan tick sayısı.
var tick: int = 0

var _frames: Array[InputFrame] = []
var _cursor: int = 0


func _init(recording: Replay, base: Config) -> void:
	replay = recording
	sim = recording.create_simulation(base)
	for i in sim.tanks.size():
		_frames.append(InputFrame.new())


func finished() -> bool:
	return tick >= replay.ticks


func step() -> void:
	if finished():
		return
	_cursor = replay.read(_cursor, _frames, sim.tanks)
	sim.step(_frames)
	tick += 1


## Sonuna gelindi ve durum aslıyla aynı.
func matches() -> bool:
	return finished() and sim.state_hash() == replay.final_hash
