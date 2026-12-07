class_name FlowField
extends RefCounted
## Hedef hücreden BFS uzaklık alanı: her hücreden hedefe bir sonraki adım bulunur.
## Tamponlar yeniden kullanılır ve arama bellek ayırmaz (güdümlü füze tick içinde kurar).
## "Sağ tıkla git" ve ileride botlar da kullanır.

var _maze: Maze
var _distance: PackedInt32Array = PackedInt32Array()
var _queue: PackedInt32Array = PackedInt32Array()
var _tail: int = 0


func build(maze: Maze, goal: Vector2i) -> void:
	_maze = maze
	var cells := maze.width * maze.height
	_distance.resize(cells)
	_distance.fill(-1)
	_queue.resize(cells)
	var start := goal.y * maze.width + goal.x
	_distance[start] = 0
	_queue[0] = start
	_tail = 1
	var head := 0
	var width := maze.width
	while head < _tail:
		var cell := _queue[head]
		head += 1
		var x := cell % width
		@warning_ignore("integer_division")
		var y := cell / width
		if x > 0 and not maze.has_vertical_wall(x, y):
			_visit(cell - 1, cell)
		if x < width - 1 and not maze.has_vertical_wall(x + 1, y):
			_visit(cell + 1, cell)
		if y > 0 and not maze.has_horizontal_wall(x, y):
			_visit(cell - width, cell)
		if y < maze.height - 1 and not maze.has_horizontal_wall(x, y + 1):
			_visit(cell + width, cell)


## Hedefe kalan adım sayısı; ulaşılamıyorsa -1.
func distance(cell: Vector2i) -> int:
	return _distance[cell.y * _maze.width + cell.x]


## Hedefe bir adım daha yakın komşu; hedefteyse kendisi.
func next_cell(cell: Vector2i) -> Vector2i:
	var here := distance(cell)
	var x := cell.x
	var y := cell.y
	if x > 0 and not _maze.has_vertical_wall(x, y) and distance(cell + Vector2i.LEFT) == here - 1:
		return cell + Vector2i.LEFT
	if (
		x < _maze.width - 1
		and not _maze.has_vertical_wall(x + 1, y)
		and distance(cell + Vector2i.RIGHT) == here - 1
	):
		return cell + Vector2i.RIGHT
	if y > 0 and not _maze.has_horizontal_wall(x, y) and distance(cell + Vector2i.UP) == here - 1:
		return cell + Vector2i.UP
	if (
		y < _maze.height - 1
		and not _maze.has_horizontal_wall(x, y + 1)
		and distance(cell + Vector2i.DOWN) == here - 1
	):
		return cell + Vector2i.DOWN
	return cell


func _visit(next: int, from: int) -> void:
	if _distance[next] < 0:
		_distance[next] = _distance[from] + 1
		_queue[_tail] = next
		_tail += 1
