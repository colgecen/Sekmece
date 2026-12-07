class_name BoardView
extends Node2D
## Harita üzerindeki hareketli görünümler. Hücre birimindedir (MazeView'in çocuğu).

const EXPLOSION_PUFFS: int = 8

var tank_views: Array[TankView] = []
var effects: Effects = Effects.new()
var bullets: BulletsView = BulletsView.new()
var arsenal: ArsenalView = ArsenalView.new()


func _init() -> void:
	add_child(arsenal)
	add_child(bullets)
	add_child(effects)


## Yeni turun tankları; `local_index` oyuncu 1'in tankıdır (halkayla işaretlenir).
func setup_round(
	sim: Simulation, config: Config, local_index: int = 0, colors: Array[Color] = []
) -> void:
	for view in tank_views:
		remove_child(view)
		view.queue_free()
	tank_views.clear()
	effects.clear()
	bullets.clear()
	bullets.radius = sim.bullets.radius
	bullets.colors = colors
	arsenal.colors = colors
	for i in sim.tanks.size():
		var view := TankView.new()
		view.setup(colors[i] if i < colors.size() else TankPalette.default_for(i), config)
		add_child(view)
		view.spawn(i == local_index)
		view.refresh(sim.tanks[i], 1.0, 0.0)
		tank_views.append(view)
	move_child(bullets, -1)
	move_child(effects, -1)
	arsenal.setup_round(sim)


## Bir tick'in olaylarını görsele çevirir.
func on_events(sim: Simulation) -> void:
	var events := sim.events
	bullets.on_tick(sim)
	arsenal.on_events(sim)
	for e in events.count:
		if events.type[e] == EventQueue.Type.BOUNCE:
			bullets.spark(events.x[e], events.y[e])
		elif events.type[e] == EventQueue.Type.EXPLOSION:
			for puff in EXPLOSION_PUFFS:
				effects.smoke(events.x[e], events.y[e], TAU * puff / EXPLOSION_PUFFS)
		elif events.type[e] == EventQueue.Type.FIRE:
			var shooter := events.a[e]
			tank_views[shooter].fire()
			effects.smoke(events.x[e], events.y[e], sim.tanks[shooter].turret_angle)


func refresh(sim: Simulation, alpha: float, delta: float) -> void:
	for i in tank_views.size():
		tank_views[i].refresh(sim.tanks[i], alpha, delta)
	bullets.refresh(sim, alpha, delta)
	effects.refresh(delta)
	arsenal.refresh(sim, delta, alpha)
