class_name BoardView
extends Node2D
## Harita üzerindeki hareketli görünümler. Hücre birimindedir (MazeView'in çocuğu).

var tank_views: Array[TankView] = []
var effects: Effects = Effects.new()


func _init() -> void:
	add_child(effects)


## Yeni turun tankları; `local_index` oyuncu 1'in tankıdır (halkayla işaretlenir).
func setup_round(sim: Simulation, config: Config, local_index: int = 0) -> void:
	for view in tank_views:
		remove_child(view)
		view.queue_free()
	tank_views.clear()
	effects.clear()
	for i in sim.tanks.size():
		var view := TankView.new()
		view.setup(TankPalette.default_for(i), config)
		add_child(view)
		view.spawn(i == local_index)
		view.refresh(sim.tanks[i], 1.0, 0.0)
		tank_views.append(view)
	move_child(effects, -1)


## Bir tick'in olaylarını görsele çevirir.
func on_events(sim: Simulation) -> void:
	var events := sim.events
	for e in events.count:
		if events.type[e] == EventQueue.Type.FIRE:
			var shooter := events.a[e]
			tank_views[shooter].fire()
			effects.smoke(events.x[e], events.y[e], sim.tanks[shooter].turret_angle)


func refresh(sim: Simulation, alpha: float, delta: float) -> void:
	for i in tank_views.size():
		tank_views[i].refresh(sim.tanks[i], alpha, delta)
	effects.refresh(delta)
