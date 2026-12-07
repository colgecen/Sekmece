class_name FlowField
extends RefCounted
## Hedef hücreden BFS uzaklık alanı: her hücreden hedefe bir sonraki adım bulunur.
## Tamponlar yeniden kullanılır. "Sağ tıkla git" ve ileride botlar kullanır.

var _maze: Maze
var _distance: PackedInt32Array = PackedInt32Array()
var _queue: PackedInt32Array = PackedInt32Array()


func build(maze: Maze, goal: Vector2i) -> void:
	_maze = maze
	var cells := maze.width * maze.height
	_distance.resize(cells)
	_distance.fill(-1)
	_queue.resize(cells)
	var start := goal.y * maze.width + goal.x
	_distance[start] = 0
	_queue[0] = start
	var head := 0
	var tail := 1
	while head < tail:
		var cell := _queue[head]
		head += 1
		@warning_ignore("integer_division")
		var at := Vector2i(cell % maze.width, cell / maze.width)
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not _open(at, step):
				continue
			var next := (at.y + step.y) * maze.width + at.x + step.x
			if _distance[next] < 0:
				_distance[next] = _distance[cell] + 1
				_queue[tail] = next
				tail += 1


## Hedefe kalan adım sayısı; ulaşılamıyorsa -1.
func distance(cell: Vector2i) -> int:
	return _distance[cell.y * _maze.width + cell.x]


## Hedefe bir adım daha yakın komşu; hedefteyse kendisi.
func next_cell(cell: Vector2i) -> Vector2i:
	var here := distance(cell)
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if _open(cell, step) and distance(cell + step) == here - 1:
			return cell + step
	return cell


## Hücreden komşuya geçiş açık mı?
func _open(cell: Vector2i, step: Vector2i) -> bool:
	var to := cell + step
	if to.x < 0 or to.y < 0 or to.x >= _maze.width or to.y >= _maze.height:
		return false
	if step.x != 0:
		return not _maze.has_vertical_wall(maxi(cell.x, to.x), cell.y)
	return not _maze.has_horizontal_wall(cell.x, maxi(cell.y, to.y))
