class_name BotSquad
extends RefCounted
## Bir turun botları ve paylaştıkları yardımcılar. Botlar insanlarla aynı InputFrame'i doldurur
## ve yalnız insanın görebildiği durumu okur (harita, tank ve mermi konumları).

## Botların rastgele akışı (sim ve harita akışlarından ayrı).
const RNG_STREAM: int = 0x42_4F_54

var bots: Array[BotController] = []
var finder: ShotFinder
var forecast: BulletForecast
var dodger: Dodger
## Merminin sahibine dokunmadığı süre (sn).
var grace: float = 0.0
var rays_per_think: int = 1
var scan_step: float = 0.0
var aim_tolerance: float = 0.0
## Bir atış için bakılan en uzun uçuş (sn).
var shot_time: float = 0.0
var turn_step: float = 0.0

# Hedef tank başına yol alanı; hedef hücre değiştirince yeniden aranır.
var _fields: Array[FlowField] = []
var _field_cell: PackedInt32Array = PackedInt32Array()
# Kutu yuvası başına yol alanı (haritada en çok birkaç kutu olur).
var _crate_fields: Array[FlowField] = []
var _crate_cell: PackedInt32Array = PackedInt32Array()


## `indices`: bot sürülen tankların sırası.
func _init(
	config: Config,
	walls: MazeWalls,
	seed_value: int,
	indices: PackedInt32Array,
	difficulties: PackedStringArray
) -> void:
	finder = ShotFinder.new(config, walls)
	forecast = BulletForecast.new(config, walls)
	dodger = Dodger.new(config)
	grace = config.get_float("bullet.self_hit_grace")
	rays_per_think = config.get_int("bots.rays_per_think")
	scan_step = deg_to_rad(config.get_float("bots.angle_scan_step_deg"))
	aim_tolerance = deg_to_rad(config.get_float("bots.aim_tolerance_deg"))
	shot_time = config.get_float("bots.shot_time")
	turn_step = deg_to_rad(config.get_float("tank.turn_rate_deg")) / config.get_int("sim.tick_hz")
	_field_cell.resize(BulletPool.MAX_OWNERS)
	_field_cell.fill(-1)
	for i in BulletPool.MAX_OWNERS:
		_fields.append(FlowField.new())
	for n in indices.size():
		var profile := BotProfile.from_config(config, difficulties[n])
		var rng := Pcg32.new(seed_value, RNG_STREAM + indices[n])
		bots.append(BotController.new(indices[n], profile, rng))


## Her sim adımından önce: botların girdilerini `inputs` içine yazar.
func update(sim: Simulation, inputs: Array[InputFrame]) -> void:
	for bot in bots:
		bot.update(sim, self, inputs[bot.index])


## Tankın bulunduğu hücreye giden yol alanı.
func field_to(sim: Simulation, index: int) -> FlowField:
	var cell := cell_of(sim, sim.tanks[index].x, sim.tanks[index].y)
	var key := cell.y * sim.walls.width + cell.x
	if _field_cell[index] != key:
		_field_cell[index] = key
		_fields[index].build(sim.walls.maze, cell)
	return _fields[index]


## `slot` numaralı kutuya giden yol alanı.
func field_to_crate(sim: Simulation, slot: int) -> FlowField:
	while _crate_fields.size() <= slot:
		_crate_fields.append(FlowField.new())
		_crate_cell.append(-1)
	var cell := cell_of(sim, sim.pickups.x[slot], sim.pickups.y[slot])
	var key := cell.y * sim.walls.width + cell.x
	if _crate_cell[slot] != key:
		_crate_cell[slot] = key
		_crate_fields[slot].build(sim.walls.maze, cell)
	return _crate_fields[slot]


static func cell_of(sim: Simulation, x: float, y: float) -> Vector2i:
	return Vector2i(
		clampi(floori(x), 0, sim.walls.width - 1), clampi(floori(y), 0, sim.walls.height - 1)
	)
