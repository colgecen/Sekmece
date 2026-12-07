class_name LaunchOptions
extends RefCounted
## Menüler gelene kadar (Faz 5) maç ayarı komut satırından verilir:
## godot --path . -- --players=2 --modes=classic,direction --target=10 --seed=7K3M9QX2

const MODE_NAMES: Dictionary = {
	"classic": PlayerControls.Mode.CLASSIC,
	"direction": PlayerControls.Mode.DIRECTION,
	"mouse": PlayerControls.Mode.MOUSE,
}
const MAX_LOCAL_PLAYERS: int = 4

var players: int = 2
## Oyuncu sırasıyla kontrol modları; eksikler klasik.
var modes: Array[PlayerControls.Mode] = []
var target: int = 0
var seed_value: int = 0


static func parse(args: PackedStringArray, config: Config) -> LaunchOptions:
	var options := LaunchOptions.new()
	options.target = config.get_int("round.target_default")
	# Tohum seçimi çekirdek dışıdır: burada gerçek rastgelelik serbest.
	options.seed_value = randi() & SeedCode.MAX_VALUE
	for arg in args:
		var pair := arg.trim_prefix("--").split("=")
		if pair.size() != 2:
			continue
		match pair[0]:
			"players":
				options.players = clampi(pair[1].to_int(), 1, MAX_LOCAL_PLAYERS)
			"modes":
				for mode_name in pair[1].split(","):
					options.modes.append(MODE_NAMES.get(mode_name, PlayerControls.Mode.CLASSIC))
			"target":
				options.target = clampi(
					pair[1].to_int(),
					config.get_int("round.target_min"),
					config.get_int("round.target_max")
				)
			"seed":
				var code := SeedCode.decode(pair[1])
				if code != SeedCode.INVALID:
					options.seed_value = code
	return options


## Oyuncuların bu oturumdaki kontrolleri: kayıtlı ayarın kopyası + komut satırı modları.
func controls(settings: Settings = null) -> Array[PlayerControls]:
	var source := Settings.new() if settings == null else Settings.from_dict(settings.to_dict())
	var list: Array[PlayerControls] = []
	for i in players:
		if i < modes.size():
			source.players[i].mode = modes[i]
		list.append(source.players[i])
	return list
