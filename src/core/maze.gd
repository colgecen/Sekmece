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
# links() önbelleği; duvar değişince boşalır.
var _links: PackedByteArray = PackedByteArray()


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


## Oyundaki harita: tohumdan üretim + döngü açma. Aynı boyut + tohum = aynı harita.
static func from_seed(size: Vector2i, seed_value: int, removal_ratio: PackedFloat64Array) -> Maze:
	var rng := Pcg32.new(seed_value)
	var maze := generate(size.x, size.y, rng)
	maze.remove_interior_walls(removal_ratio[0], removal_ratio[1], rng)
	return maze


## Ayaktaki iç duvarların [ratio_low, ratio_high] kadarını rastgele siler ve silinen sayıyı döner.
## Döngü açmak içindir. Duvar silmek bağlantıyı koparamaz; dış çerçeve aday değildir.
func remove_interior_walls(ratio_low: float, ratio_high: float, rng: Pcg32) -> int:
	# Aday kodu: dikey duvar için indeks * 2, yatay için indeks * 2 + 1.
	var candidates := PackedInt32Array()
	for y in height:
		for x in range(1, width):
			if has_vertical_wall(x, y):
				candidates.append(_vertical_index(x, y) * 2)
	for y in range(1, height):
		for x in width:
			if has_horizontal_wall(x, y):
				candidates.append(_horizontal_index(x, y) * 2 + 1)

	var total := candidates.size()
	# Pay (1e-9): 0.2 * 15 = 3.0000000000000004 gibi sonuçlar yukarı yuvarlanmasın.
	var most := floori(ratio_high * total + 1e-9)
	var least := mini(ceili(ratio_low * total - 1e-9), most)
	var count := least + rng.next_bounded(most - least + 1)

	# Kısmi Fisher-Yates: yalnız ilk `count` aday karıştırılır.
	for i in count:
		_links.clear()
		var j := i + rng.next_bounded(total - i)
		var code := candidates[j]
		candidates[j] = candidates[i]
		@warning_ignore("integer_division")
		var index := code / 2
		if code % 2 == 0:
			_vertical[index] = 0
		else:
			_horizontal[index] = 0
	return count


func has_vertical_wall(x: int, y: int) -> bool:
	return _vertical[_vertical_index(x, y)] != 0


func has_horizontal_wall(x: int, y: int) -> bool:
	return _horizontal[_horizontal_index(x, y)] != 0


func set_vertical_wall(x: int, y: int, present: bool) -> void:
	_vertical[_vertical_index(x, y)] = 1 if present else 0
	_links.clear()


func set_horizontal_wall(x: int, y: int, present: bool) -> void:
	_horizontal[_horizontal_index(x, y)] = 1 if present else 0
	_links.clear()


## Hücre başına (satır sıralı) açık komşular: 1 sol, 2 sağ, 4 yukarı, 8 aşağı.
## Dış çerçeve hiçbir zaman açık sayılmaz. Yol aramanın hızlı yolu; bir kez hesaplanır.
func links() -> PackedByteArray:
	if not _links.is_empty():
		return _links
	_links.resize(width * height)
	for y in height:
		for x in width:
			var open := 0
			if x > 0 and not has_vertical_wall(x, y):
				open |= 1
			if x < width - 1 and not has_vertical_wall(x + 1, y):
				open |= 2
			if y > 0 and not has_horizontal_wall(x, y):
				open |= 4
			if y < height - 1 and not has_horizontal_wall(x, y + 1):
				open |= 8
			_links[y * width + x] = open
	return _links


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
