class_name Replay
extends RefCounted
## Bir turun kaydı (ARCHITECTURE §5): turu kurmak için gerekenler ve tick başına girdiler.
## Oynatma aynı çekirdeği aynı girdilerle koşturur; son durum özeti doğrulamadır.
##
## Girdi: tank başına 2 bayt (+ nişan varsa 2).
##   1. bayt: move_x, move_y, turn, thrust (ikişer bit, değer + 1)
##   2. bayt: ateş, ateş basışı, iptal, nişan var, anında dönüş

const MAGIC: String = "TTR3"
const MOST_TANKS: int = 8
## Bozuk dosyanın belleği şişirmesini önleyen üst sınır (yaklaşık 9 saatlik 8 tanklık tur).
const MOST_BYTES: int = 64 * 1024 * 1024
const AIM_STEPS: int = 65536
## Kayıtta geçebilecek kural setleri, bot zorlukları ve en büyük harita kenarı.
const PRESETS: PackedStringArray = ["classic", "chaos", "bullets_only", "fast", "custom"]
const LEVELS: PackedStringArray = ["", "easy", "normal", "hard"]
const MOST_SIDE: int = 256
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
## Tur başındaki maç skorları: kutuların doğduğu yeri etkiler.
var scores: PackedInt32Array = PackedInt32Array()
## Bu elde silah kutusu çıkıyor mu.
var crates: bool = true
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
	if build_version != version or hash_of(rules_from(base)) != config_hash:
		return false
	var least := base.get_int_pair("grid.min_size")
	var most := base.get_int_pair("grid.max_size")
	return size.x >= least.x and size.y >= least.y and size.x <= most.x and size.y <= most.y


func rules_from(base: Config) -> Config:
	return MatchRules.apply(base, preset, custom)


## Turun başlangıç durumu. Oyun da turu bununla kurar: kayıt ve oynatma aynı yoldan geçer.
func create_simulation(base: Config) -> Simulation:
	var rules := rules_from(base)
	var maze := Maze.from_seed(size, seed_value, rules.get_float_pair("grid.wall_removal_ratio"))
	var walls := MazeWalls.build(maze, rules.get_float("grid.wall_thickness"))
	var sim := Simulation.new(rules, walls, seed_value)
	Spawner.place_tanks(sim, colors.size(), rules)
	sim.pickups.scores = scores.duplicate()
	if crates:
		# Seyrek gelen kutulu elde ilk kutu bekletilmez.
		sim.pickups.countdown = roundi(
			rules.get_float("pickups.first_delay") * rules.get_int("sim.tick_hz")
		)
	else:
		sim.pickups.kinds = PackedInt32Array()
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
		body.put_u32(scores[i] if i < scores.size() else 0)
	body.put_u8(1 if crates else 0)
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


## Okunamayan, kesik, bozuk ya da saçma içerikli veride null döner. Dosya paylaşılabilir:
## sağlama doğru olsa da hiçbir uzunluk ve değer doğrulanmadan kullanılmaz.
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
	if not replay._read_header(body):
		return null
	var length := body.get_u32()
	if length > MOST_BYTES:
		return null
	if length > 0:
		var stored := body.get_u32()
		if stored == 0 or stored > body.get_available_bytes():
			return null
		var packed: PackedByteArray = body.get_data(stored)[1]
		replay.inputs = packed.decompress(length, FileAccess.COMPRESSION_ZSTD)
	return replay if replay._consistent() else null


func _read_header(body: StreamPeerBuffer) -> bool:
	return _read_round(body) and _read_tanks(body) and _read_totals(body)


## Sürüm, tohum, boyut, kurallar.
func _read_round(body: StreamPeerBuffer) -> bool:
	var build: Variant = _read_text(body)
	if build == null or body.get_available_bytes() < 12:
		return false
	version = build
	seed_value = body.get_64()
	size = Vector2i(body.get_u16(), body.get_u16())
	var rule_set: Variant = _read_text(body)
	var values_text: Variant = _read_text(body)
	if rule_set == null or values_text == null or not PRESETS.has(rule_set):
		return false
	preset = rule_set
	var values: Variant = JSON.parse_string(values_text)
	if not (values is Dictionary) or body.get_available_bytes() < 8:
		return false
	custom = _whole_numbers(values)
	config_hash = body.get_64()
	return true


func _read_tanks(body: StreamPeerBuffer) -> bool:
	var tanks := body.get_u8() if body.get_available_bytes() > 0 else 0
	if tanks < 1 or tanks > MOST_TANKS or not _size_fits(tanks):
		return false
	for i in tanks:
		var color: Variant = _read_text(body)
		var level: Variant = _read_text(body)
		if color == null or level == null:
			return false
		if not Color.html_is_valid(color) or not LEVELS.has(level):
			return false
		if body.get_available_bytes() < 4:
			return false
		colors.append(color)
		bots.append(level)
		scores.append(body.get_u32())
	return true


func _read_totals(body: StreamPeerBuffer) -> bool:
	if body.get_available_bytes() < 17:
		return false
	crates = body.get_u8() != 0
	ticks = body.get_u32()
	final_hash = body.get_64()
	return true


func _size_fits(tanks: int) -> bool:
	return (
		size.x >= 1
		and size.y >= 1
		and size.x <= MOST_SIDE
		and size.y <= MOST_SIDE
		and size.x * size.y >= tanks
	)


## Uzunluğu veriyi aşan metinde null (motor okuyucusu böyle bir uzunlukta çöker).
static func _read_text(body: StreamPeerBuffer) -> Variant:
	if body.get_available_bytes() < 4:
		return null
	var length := body.get_u32()
	if length > body.get_available_bytes():
		return null
	var bytes: PackedByteArray = body.get_data(length)[1] if length > 0 else PackedByteArray()
	return bytes.get_string_from_utf8()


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
