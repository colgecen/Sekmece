class_name MatchTally
extends RefCounted
## Maç boyunca tank başına sayaçlar (olay kuyruğundan) ve eğlenceli unvanlar (SPEC §5).

## "Keskin Nişancı" için en az atış: tek şanslı atış sayılmaz.
const SHARP_MINIMUM_SHOTS: int = 3

var shots: PackedInt32Array = PackedInt32Array()
var kills: PackedInt32Array = PackedInt32Array()
var self_hits: PackedInt32Array = PackedInt32Array()


func _init(tank_count: int) -> void:
	shots.resize(tank_count)
	kills.resize(tank_count)
	self_hits.resize(tank_count)


## Her sim adımından sonra çağrılır.
func record(events: EventQueue) -> void:
	for e in events.count:
		# Lazer mermi doğurmaz, kendi olayı vardır.
		if events.type[e] == EventQueue.Type.FIRE or events.type[e] == EventQueue.Type.LASER:
			shots[events.a[e]] += 1
		elif events.type[e] == EventQueue.Type.DEATH:
			if events.a[e] == events.b[e]:
				self_hits[events.a[e]] += 1
			else:
				kills[events.b[e]] += 1


## [çeviri anahtarı, tank, gösterilecek değer] satırları; kazananı olmayan unvan atlanır.
## Eşitlikte sırası önce olan tank alır.
func titles() -> Array[Array]:
	var list: Array[Array] = []
	var most_self := _leader(self_hits)
	if most_self >= 0:
		list.append(["title.self", most_self, str(self_hits[most_self])])
	var sharp := -1
	var best := 0.0
	for i in shots.size():
		# Tek atış birden çok tank vurabilir (lazer, frag): isabet %100'de kalır.
		var accuracy := minf(float(kills[i]) / maxi(shots[i], 1), 1.0)
		if shots[i] >= SHARP_MINIMUM_SHOTS and accuracy > best:
			best = accuracy
			sharp = i
	if sharp >= 0:
		list.append(["title.sharp", sharp, "%d%%" % roundi(best * 100.0)])
	var busiest := _leader(shots)
	if busiest >= 0:
		list.append(["title.shots", busiest, str(shots[busiest])])
	return list


static func _leader(counts: PackedInt32Array) -> int:
	var leader := -1
	var best := 0
	for i in counts.size():
		if counts[i] > best:
			best = counts[i]
			leader = i
	return leader
