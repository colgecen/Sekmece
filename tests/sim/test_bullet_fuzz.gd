extends PhysicsTestBase
## S-BUL-1: tünelleme yok. 200 labirent x 500 = 100 000 mermi, hız en çok 3 x normal.
## Her tick'te her merminin merkezi duvara (r - 1e-6)'dan fazla yaklaşmamalı.
##
## `full` kapısında 100 tick; `scripts/verify.sh fuzz` (SIM_FULL=1) katalogdaki 2000 tick'i koşar
## ve süreyi kısaltmak için labirentleri ayrı süreçlere böler (SIM_SHARD / SIM_SHARDS).
## İş parçacığı kullanılmaz: GDScript'te birbirlerini kilitleyip yavaşlatıyorlar (ölçüldü).

const MAZES := 200
const BULLETS_PER_MAZE := 500
const QUICK_TICKS := 100
const FULL_TICKS := 2000
const SIZES: Array[Vector2i] = [
	Vector2i(6, 4), Vector2i(8, 5), Vector2i(12, 7), Vector2i(18, 10), Vector2i(28, 16)
]

var _failures: Array[String] = []
var _bounces: int = 0
var _diag: int = 0
var _bullets: int = 0


## Tek labirentin tüm mermileri.
func _run_maze(index: int, ticks: int) -> void:
	var size := SIZES[index % SIZES.size()]
	var walls := _map(size, 1000 + index)
	var pool := _pool(BULLETS_PER_MAZE)
	var events := EventQueue.new()
	var rng := Pcg32.new(index, 7)
	var radius := pool.radius
	var max_speed := 3.0 * _config().get_float("bullet.speed")
	for i in BULLETS_PER_MAZE:
		var start := _free_point(walls, rng, radius)
		var angle := rng.next_float() * TAU
		var speed := rng.next_float() * max_speed
		pool.spawn(start[0], start[1], cos(angle) * speed, sin(angle) * speed, 0)
	_bullets += pool.count

	for tick in ticks:
		events.clear()
		pool.step(walls, DT, events)
		_bounces += events.count + events.dropped
		events.dropped = 0
		for i in pool.count:
			if _penetrates(walls, pool.x[i], pool.y[i], radius):
				_failures.append(
					(
						"labirent=%d mermi=%d tick=%d (%f, %f)"
						% [index, pool.id[i], tick, pool.x[i], pool.y[i]]
					)
				)
				return
	_diag += pool.diag


func test_no_bullet_ever_tunnels_through_a_wall() -> void:
	var ticks := FULL_TICKS if OS.get_environment("SIM_FULL") == "1" else QUICK_TICKS
	var shards := maxi(OS.get_environment("SIM_SHARDS").to_int(), 1)
	var shard := OS.get_environment("SIM_SHARD").to_int()
	var started := Time.get_ticks_msec()
	for index in range(shard, MAZES, shards):
		_run_maze(index, ticks)
	var seconds := (Time.get_ticks_msec() - started) / 1000.0
	gut.p(
		(
			"mermi=%d tick=%d parça=%d/%d sekme=%d diag=%d süre=%.1f sn"
			% [_bullets, ticks, shard + 1, shards, _bounces, _diag, seconds]
		)
	)
	assert_eq(_bullets, BULLETS_PER_MAZE * range(shard, MAZES, shards).size())
	assert_gt(_bounces, _bullets, "mermi başına ortalama en az bir sekme olmalı")
	assert_eq(_failures.size(), 0, "%s" % [_failures.slice(0, 5)])
	assert_eq(_diag, 0)
