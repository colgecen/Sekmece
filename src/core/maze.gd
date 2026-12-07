class_name Maze
extends RefCounted
## Izgara labirent: hücreler arasındaki duvar parçaları ve yinelemeli backtracker üretimi.
##
## Dikey duvar (x, y): x = 0..width çizgisi üzerinde, y satırında.
## Yatay duvar (x, y): y = 0..height çizgisi üzerinde, x sütununda.
## Böylece her duvar parçası tek yerde tutulur ve iki komşu hücre aynı parçayı görür.

var width: int
var height: int

var _vertical: PackedByteArray = PackedByteArray()
var _horizontal: PackedByteArray = PackedByteArray()


## Tüm duvarları dolu bir ızgara kurar.
func _init(grid_width: int, grid_height: int) -> void:
	assert(grid_width > 0 and grid_height > 0, "labirent boyutu pozitif olmalı")
	width = grid_width
	height = grid_height
	_vertical.resize((width + 1) * height)
	_vertical.fill(1)
	_horizontal.resize(width * (height + 1))
	_horizontal.fill(1)


## Döngüsüz, tamamen bağlantılı bir labirent üretir. Aynı boyut + aynı rng durumu = aynı sonuç.
## Özyineleme yerine açık yığın kullanılır: büyük ızgarada çağrı yığını taşamaz.
static func generate(grid_width: int, grid_height: int, rng: Pcg32) -> Maze:
	var maze := Maze.new(grid_width, grid_height)
	var visited := PackedByteArray()
	visited.resize(grid_width * grid_height)

	var start := rng.next_bounded(grid_width * grid_height)
	visited[start] = 1
	var stack := PackedInt32Array([start])
	var options := PackedInt32Array()

	while not stack.is_empty():
		var cell := stack[stack.size() - 1]
		var x := cell % grid_width
		@warning_ignore("integer_division")
		var y := cell / grid_width

		options.clear()
		if x > 0 and visited[cell - 1] == 0:
			options.append(cell - 1)
		if x < grid_width - 1 and visited[cell + 1] == 0:
			options.append(cell + 1)
		if y > 0 and visited[cell - grid_width] == 0:
			options.append(cell - grid_width)
		if y < grid_height - 1 and visited[cell + grid_width] == 0:
			options.append(cell + grid_width)

		if options.is_empty():
			stack.resize(stack.size() - 1)
			continue

		var next := options[rng.next_bounded(options.size())]
		maze._open_between(cell, next)
		visited[next] = 1
		stack.append(next)

	return maze


func has_vertical_wall(x: int, y: int) -> bool:
	return _vertical[_vertical_index(x, y)] != 0


func has_horizontal_wall(x: int, y: int) -> bool:
	return _horizontal[_horizontal_index(x, y)] != 0


func set_vertical_wall(x: int, y: int, present: bool) -> void:
	_vertical[_vertical_index(x, y)] = 1 if present else 0


func set_horizontal_wall(x: int, y: int, present: bool) -> void:
	_horizontal[_horizontal_index(x, y)] = 1 if present else 0


## Boyut dahil tam harita durumu: eşitlik denetimi ve özet (hash) için.
func to_bytes() -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_u32(0, width)
	bytes.encode_u32(4, height)
	bytes.append_array(_vertical)
	bytes.append_array(_horizontal)
	return bytes


func _vertical_index(x: int, y: int) -> int:
	assert(x >= 0 and x <= width and y >= 0 and y < height, "dikey duvar sınır dışı")
	return y * (width + 1) + x


func _horizontal_index(x: int, y: int) -> int:
	assert(x >= 0 and x < width and y >= 0 and y <= height, "yatay duvar sınır dışı")
	return y * width + x


## İki komşu hücre (satır sıralı indeks) arasındaki duvarı kaldırır.
func _open_between(a: int, b: int) -> void:
	var low := mini(a, b)
	var x := low % width
	@warning_ignore("integer_division")
	var y := low / width
	# Genişlik 1 iken komşular yalnız dikeyde olabilir, bu yüzden satır farkı sınanır.
	if absi(a - b) == 1 and width > 1:
		set_vertical_wall(x + 1, y, false)
	else:
		set_horizontal_wall(x, y + 1, false)
