class_name Weapon
extends RefCounted
## Silah türleri (WEAPONS). Tank bir anda tek silah taşır.

enum Kind { NONE, LASER, FRAG, GATLING, HOMING, RC, SHIELD, DRILL }

## Çeviri anahtarları, Kind sırasıyla.
const KEYS: PackedStringArray = [
	"",
	"weapon.laser",
	"weapon.frag",
	"weapon.gatling",
	"weapon.homing",
	"weapon.rc",
	"weapon.shield",
	"weapon.drill"
]


## Kutudan çıkabilecek (çekirdekte davranışı olan) silahlar.
static func available() -> PackedInt32Array:
	return PackedInt32Array(
		[Kind.LASER, Kind.FRAG, Kind.GATLING, Kind.HOMING, Kind.RC, Kind.SHIELD, Kind.DRILL]
	)
