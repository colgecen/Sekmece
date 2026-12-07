class_name PhysicsTestBase
extends GutTest
## Fizik senaryoları için ortak kurulum ve çözücüden bağımsız denetimler.

const DT := 1.0 / 120.0
const SKIN_TOLERANCE := 1e-6

var _cached_config: Config


func _config() -> Config:
	# Döngü içinden de çağrılır: dosya bir kez okunur.
	if _cached_config == null:
		_cached_config = Config.load_default()
	return _cached_config


func _thickness() -> float:
	return _config().get_float("grid.wall_thickness")


func _radius() -> float:
	return _config().get_float("bullet.radius")


## Tohumlu oyun haritası.
func _map(size: Vector2i, seed_value: int) -> MazeWalls:
	var ratio := _config().get_float_pair("grid.wall_removal_ratio")
	return MazeWalls.build(Maze.from_seed(size, seed_value, ratio), _thickness())


## Yalnız dış çerçeve; `walls` ile istenen iç duvarlar eklenir: ["v", x, y] ya da ["h", x, y].
func _box(size: Vector2i, walls: Array = []) -> MazeWalls:
	var maze := Maze.new(size.x, size.y)
	for y in size.y:
		for x in range(1, size.x):
			maze.set_vertical_wall(x, y, false)
	for y in range(1, size.y):
		for x in size.x:
			maze.set_horizontal_wall(x, y, false)
	for wall: Array in walls:
		if wall[0] == "v":
			maze.set_vertical_wall(wall[1], wall[2], true)
		else:
			maze.set_horizontal_wall(wall[1], wall[2], true)
	return MazeWalls.build(maze, _thickness())


func _pool(capacity: int = 64, lifetime_ticks: int = 1000000) -> BulletPool:
	return BulletPool.new(capacity, _radius(), lifetime_ticks)


## (x, y) noktasının çevre hücrelerdeki duvarlara en kısa uzaklığı.
func _clearance(walls: MazeWalls, x: float, y: float) -> float:
	var best := INF
	var gx := clampi(floori(x), 0, walls.width - 1)
	var gy := clampi(floori(y), 0, walls.height - 1)
	var cell := gy * walls.width + gx
	for k in range(walls.cell_start[cell], walls.cell_start[cell + 1]):
		var w := walls.cell_items[k]
		var dx := maxf(maxf(walls.min_x[w] - x, x - walls.max_x[w]), 0.0)
		var dy := maxf(maxf(walls.min_y[w] - y, y - walls.max_y[w]), 0.0)
		best = minf(best, sqrt(dx * dx + dy * dy))
	return best


## Mermi merkezi duvara (r - 1e-6)'dan fazla yaklaşmış ya da haritadan çıkmış mı?
func _penetrates(walls: MazeWalls, x: float, y: float, radius: float) -> bool:
	if x < 0.0 or y < 0.0 or x > walls.width or y > walls.height:
		return true
	return _clearance(walls, x, y) < radius - SKIN_TOLERANCE


## Duvarlara değmeyen rastgele bir nokta döndürür (x, y).
func _free_point(walls: MazeWalls, rng: Pcg32, margin: float) -> PackedFloat64Array:
	while true:
		var x := rng.next_float() * walls.width
		var y := rng.next_float() * walls.height
		if _clearance(walls, x, y) > margin:
			return PackedFloat64Array([x, y])
	return PackedFloat64Array()
