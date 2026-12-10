class_name BoardView
extends Node2D
## Harita üzerindeki hareketli görünümler. Hücre birimindedir (MazeView'in çocuğu).

const EXPLOSION_PUFFS: int = 8

var tank_views: Array[TankView] = []
var effects: Effects = Effects.new()
var bullets: BulletsView = BulletsView.new()
var arsenal: ArsenalView = ArsenalView.new()
var tracks: TrackView = TrackView.new()
var wreckage: Wreckage = Wreckage.new()

var show_numbers: bool = false
var show_patterns: bool = false

var _colors: Array[Color] = []


func _init() -> void:
	# Alttan üste: palet izi, yanık izi, kutular, tanklar, parçalar, mermiler, duman.
	add_child(tracks)
	add_child(wreckage.ground)
	add_child(arsenal)
	add_child(wreckage)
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
	_colors = colors
	tracks.setup_round(sim.tanks.size(), config)
	wreckage.setup_round(sim.walls, config)
	bullets.radius = sim.bullets.radius
	bullets.colors = colors
	arsenal.colors = colors
	for i in sim.tanks.size():
		var view := TankView.new()
		view.tank_index = i
		view.setup(colors[i] if i < colors.size() else TankPalette.default_for(i), config)
		view.set_marks(show_numbers, show_patterns)
		add_child(view)
		view.spawn(i == local_index)
		view.refresh(sim.tanks[i], 1.0, 0.0)
		tank_views.append(view)
	move_child(wreckage, -1)
	move_child(bullets, -1)
	move_child(effects, -1)
	arsenal.setup_round(sim)


## Tank numarası ve desen işaretlerini (erişilebilirlik) açar ya da kapatır.
func set_marks(numbers: bool, patterns: bool) -> void:
	show_numbers = numbers
	show_patterns = patterns
	for view in tank_views:
		view.set_marks(numbers, patterns)


## Rengi bir kez alan görünümler temaya göre yenilenir (diğerleri her karede çizilir).
func restyle() -> void:
	for view in tank_views:
		view.marker.default_color = Tokens.TEXT
	arsenal.restyle()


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
		elif events.type[e] == EventQueue.Type.DEATH:
			_wreck(sim, events.a[e], events.b[e], Vector2(events.x[e], events.y[e]))


func refresh(sim: Simulation, alpha: float, delta: float) -> void:
	for i in tank_views.size():
		tank_views[i].refresh(sim.tanks[i], alpha, delta)
	tracks.refresh(sim, delta)
	wreckage.refresh(delta)
	bullets.refresh(sim, alpha, delta)
	effects.refresh(delta)
	arsenal.refresh(sim, delta, alpha)


## Parçalar merminin gittiği yöne savrulur: vuruş noktasından tank merkezine doğru. Lazer ve
## patlama olayı merkezi bildirir; o zaman vuranın yönü alınır.
func _wreck(sim: Simulation, victim: int, killer: int, hit: Vector2) -> void:
	var tank := sim.tanks[victim]
	var centre := Vector2(tank.x, tank.y)
	var push := centre - hit
	if push.length() < 0.01 and killer >= 0 and killer != victim:
		push = centre - Vector2(sim.tanks[killer].x, sim.tanks[killer].y)
	var color := _colors[victim] if victim < _colors.size() else TankPalette.default_for(victim)
	wreckage.explode(tank.x, tank.y, tank.angle, color, push.normalized())
