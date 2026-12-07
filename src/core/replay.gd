class_name Replay
extends RefCounted
## Bir turun kaydı (ARCHITECTURE §5): turu kurmak için gerekenler ve tick başına girdiler.
## Oynatma aynı çekirdeği aynı girdilerle koşturur; son durum özeti doğrulamadır.
##
## Girdi: tank başına 2 bayt (+ nişan varsa 2).
##   1. bayt: move_x, move_y, turn, thrust (ikişer bit, değer + 1)
##   2. bayt: ateş, ateş basışı, iptal, nişan var, anında dönüş

const MAGIC: String = "TTR1"
const MOST_TANKS: int = 8
## Bozuk dosyanın belleği şişirmesini önleyen üst sınır (yaklaşık 9 saatlik 8 tanklık tur).
const MOST_BYTES: int = 64 * 1024 * 1024
const AIM_STEPS: int = 65536
const FIRE: int = 1
const PRESSED: int = 2
const CANCEL: int = 4
const AIM: int = 8
const INSTANT: int = 16

var version: String = ""
var seed_value: int = 0
var size: Vector2i = Vector2i.ZERO
var preset: String = "classic"
var custom: Dictionary = {}
## Turda kullanılan kuralların özeti: denge sayıları değiştiyse kayıt oynatılamaz.
var config_hash: int = 0
## Tank başına renk (html) ve bot zorluğu ("" = insan).
var colors: PackedStringArray = PackedStringArray()
var bots: PackedStringArray = PackedStringArray()
var ticks: int = 0
var final_hash: int = 0
var inputs: PackedByteArray = PackedByteArray()


static func start(
	build_version: String,
	base: Config,
	rule_set: String,
	custom_values: Dictionary,
	map_size: Vector2i,
	round_seed: int,
	tank_colors: PackedStringArray,
	tank_bots: PackedStringArray
) -> Replay:
	var replay := Replay.new()
	replay.version = build_version
	replay.preset = rule_set
	replay.custom = custom_values.duplicate()
	replay.size = map_size
	replay.seed_value = round_seed
	replay.colors = tank_colors.duplicate()
	replay.bots = tank_bots.duplicate()
	replay.config_hash = hash_of(MatchRules.apply(base, rule_set, custom_values))
	return replay


static func hash_of(rules: Config) -> int:
	return Simulation.fnv1a(JSON.stringify(rules.snapshot(), "", true).to_utf8_buffer())


## Bu derleme ve bu denge sayıları kaydı aslına uygun oynatabilir mi.
func compatible(build_version: String, base: Config) -> bool:
	return build_version == version and hash_of(rules_from(base)) == config_hash


func rules_from(base: Config) -> Config:
	return MatchRules.apply(base, preset, custom)


## Turun başlangıç durumu. Oyun da turu bununla kurar: kayıt ve oynatma aynı yoldan geçer.
func create_simulation(base: Config) -> Simulation:
	var rules := rules_from(base)
	var maze := Maze.from_seed(size, seed_value, rules.get_float_pair("grid.wall_removal_ratio"))
	var walls := MazeWalls.build(maze, rules.get_float("grid.wall_thickness"))
	var sim := Simulation.new(rules, walls, seed_value)
	Spawner.place_tanks(sim, colors.size(), rules)
	return sim


## sim.step'ten hemen önce çağrılır. Nişan açısı saklanabildiği hassasiyete yuvarlanır ve
## çerçeveye de yazılır: oyun ile oynatma bit bit aynı girdiyi görür.
func record(frames: Array[InputFrame], tanks: Array[TankState]) -> void:
	for i in colors.size():
		var frame := frames[i]
		inputs.append(
			(
				(frame.move_x + 1)
				| ((frame.move_y + 1) << 2)
				| ((frame.turn + 1) << 4)
				| ((frame.thrust + 1) << 6)
			)
		)
		var flags := (
			(FIRE if frame.fire else 0)
			| (PRESSED if frame.fire_pressed else 0)
			| (CANCEL if frame.cancel else 0)
			| (INSTANT if tanks[i].instant_turn else 0)
		)
		if is_nan(frame.aim_angle):
			inputs.append(flags)
			continue
		var step := roundi(frame.aim_angle / TAU * AIM_STEPS) & 0xFFFF
		frame.aim_angle = _angle_of(step)
		inputs.append(flags | AIM)
		inputs.append(step & 0xFF)
		inputs.append(step >> 8)
	ticks += 1


## `cursor`'daki tick'i çerçevelere yazar ve sonraki konumu döner.
func read(cursor: int, frames: Array[InputFrame], tanks: Array[TankState]) -> int:
	for i in colors.size():
		var axes := inputs[cursor]
		var flags := inputs[cursor + 1]
		cursor += 2
		var frame := frames[i]
		frame.move_x = (axes & 3) - 1
		frame.move_y = ((axes >> 2) & 3) - 1
		frame.turn = ((axes >> 4) & 3) - 1
		frame.thrust = ((axes >> 6) & 3) - 1
		frame.fire = flags & FIRE != 0
		frame.fire_pressed = flags & PRESSED != 0
		frame.cancel = flags & CANCEL != 0
		tanks[i].instant_turn = flags & INSTANT != 0
		frame.aim_angle = NAN
		if flags & AIM != 0:
			frame.aim_angle = _angle_of(inputs[cursor] | (inputs[cursor + 1] << 8))
			cursor += 2
	return cursor


func finish(state_hash: int) -> void:
	final_hash = state_hash


func to_bytes() -> PackedByteArray:
	var body := StreamPeerBuffer.new()
	body.put_utf8_string(version)
	body.put_64(seed_value)
	body.put_u16(size.x)
	body.put_u16(size.y)
	body.put_utf8_string(preset)
	body.put_utf8_string(JSON.stringify(custom))
	body.put_64(config_hash)
	body.put_u8(colors.size())
	for i in colors.size():
		body.put_utf8_string(colors[i])
		body.put_utf8_string(bots[i])
	body.put_u32(ticks)
	body.put_64(final_hash)
	body.put_u32(inputs.size())
	if not inputs.is_empty():
		var packed := inputs.compress(FileAccess.COMPRESSION_ZSTD)
		body.put_u32(packed.size())
		body.put_data(packed)
	var data := body.data_array
	var file := StreamPeerBuffer.new()
	file.put_data(MAGIC.to_ascii_buffer())
	file.put_64(Simulation.fnv1a(data))
	file.put_data(data)
	return file.data_array


## Okunamayan, kesik ya da bozuk veride null döner.
static func from_bytes(bytes: PackedByteArray) -> Replay:
	var header := MAGIC.length() + 8
	if bytes.size() <= header or bytes.slice(0, MAGIC.length()) != MAGIC.to_ascii_buffer():
		return null
	var data := bytes.slice(header)
	if bytes.decode_s64(MAGIC.length()) != Simulation.fnv1a(data):
		return null
	var body := StreamPeerBuffer.new()
	body.data_array = data
	var replay := Replay.new()
	replay.version = body.get_utf8_string()
	replay.seed_value = body.get_64()
	replay.size = Vector2i(body.get_u16(), body.get_u16())
	replay.preset = body.get_utf8_string()
	var values: Variant = JSON.parse_string(body.get_utf8_string())
	if not (values is Dictionary):
		return null
	replay.custom = _whole_numbers(values)
	replay.config_hash = body.get_64()
	var tanks := body.get_u8()
	if tanks < 1 or tanks > MOST_TANKS or replay.size.x < 1 or replay.size.y < 1:
		return null
	for i in tanks:
		replay.colors.append(body.get_utf8_string())
		replay.bots.append(body.get_utf8_string())
	replay.ticks = body.get_u32()
	replay.final_hash = body.get_64()
	var length := body.get_u32()
	if length > MOST_BYTES:
		return null
	if length > 0:
		var packed: Array = body.get_data(body.get_u32())
		if packed[0] != OK:
			return null
		replay.inputs = (packed[1] as PackedByteArray).decompress(
			length, FileAccess.COMPRESSION_ZSTD
		)
	return replay if replay._consistent() else null


## Girdi akışı tam olarak `ticks` tick tutuyor mu (oynatma sınır dışına taşmasın).
func _consistent() -> bool:
	var cursor := 0
	for tick in ticks:
		for i in colors.size():
			if cursor + 2 > inputs.size():
				return false
			cursor += 4 if inputs[cursor + 1] & AIM != 0 else 2
	return cursor == inputs.size()


static func _angle_of(step: int) -> float:
	var signed := step - AIM_STEPS if step >= AIM_STEPS / 2.0 else step
	return float(signed) * TAU / AIM_STEPS


## JSON tüm sayıları float okur; tam olanlar int'e döner.
static func _whole_numbers(values: Dictionary) -> Dictionary:
	var result := {}
	for key: Variant in values:
		var value: Variant = values[key]
		result[key] = int(value) if value is float and value == floorf(value) else value
	return result
