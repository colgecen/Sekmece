class_name MazeTestBase
extends GutTest
## Labirent testleri için ortak, üreticiden bağımsız yardımcılar.


func _preset_size(preset: String) -> Vector2i:
	return Config.load_default().get_int_pair("grid.size_presets." + preset)


func _make(width: int, height: int, seed_value: int) -> Maze:
	return Maze.generate(width, height, Pcg32.new(seed_value))


## Üreticiden bağımsız taşma doldurma: yalnızca duvar sorgularını kullanır.
func _reachable_cells(maze: Maze) -> int:
	var seen := PackedByteArray()
	seen.resize(maze.width * maze.height)
	seen[0] = 1
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var open: Array[Vector2i] = []
		if c.x > 0 and not maze.has_vertical_wall(c.x, c.y):
			open.append(c + Vector2i.LEFT)
		if c.x < maze.width - 1 and not maze.has_vertical_wall(c.x + 1, c.y):
			open.append(c + Vector2i.RIGHT)
		if c.y > 0 and not maze.has_horizontal_wall(c.x, c.y):
			open.append(c + Vector2i.UP)
		if c.y < maze.height - 1 and not maze.has_horizontal_wall(c.x, c.y + 1):
			open.append(c + Vector2i.DOWN)
		for n in open:
			var i := n.y * maze.width + n.x
			if seen[i] == 0:
				seen[i] = 1
				queue.append(n)
	return queue.size()


func _open_interior_walls(maze: Maze) -> int:
	var count := 0
	for y in maze.height:
		for x in range(1, maze.width):
			if not maze.has_vertical_wall(x, y):
				count += 1
	for y in range(1, maze.height):
		for x in maze.width:
			if not maze.has_horizontal_wall(x, y):
				count += 1
	return count


func _has_full_border(maze: Maze) -> bool:
	for y in maze.height:
		if not maze.has_vertical_wall(0, y) or not maze.has_vertical_wall(maze.width, y):
			return false
	for x in maze.width:
		if not maze.has_horizontal_wall(x, 0) or not maze.has_horizontal_wall(x, maze.height):
			return false
	return true
