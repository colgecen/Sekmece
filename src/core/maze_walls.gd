class_name MazeWalls
extends RefCounted
## Labirent duvarlarının çarpışma ve çizim biçimi: eksen hizalı, birleştirilmiş dikdörtgenler
## ve her hücreye değen duvarların tablosu (PHYSICS §4).
##
## Koordinatlar hücre birimindedir ve 64-bit tutulur. Uçlar karedir: her dikdörtgen iki ucunda
## kalınlığın yarısı kadar taşar, böylece köşelerde boşluk kalmaz.
## Hücre tablosu düz dizilerdir (sıcak yolda bellek ayırmadan gezilir): (x, y) hücresinin
## duvarları cell_items[cell_start[i] .. cell_start[i + 1] - 1], i = y * width + x.

## Duvarların üretildiği labirent (hücre bağlantısı: yol bulma için).
var maze: Maze
var width: int = 0
var height: int = 0
var count: int = 0
## Tüm duvar geometrisi ızgara çizgilerinden en çok bu kadar uzaktadır (çarpışma hızlı yolu).
var half_thickness: float = 0.0
var min_x: PackedFloat64Array = PackedFloat64Array()
var min_y: PackedFloat64Array = PackedFloat64Array()
var max_x: PackedFloat64Array = PackedFloat64Array()
var max_y: PackedFloat64Array = PackedFloat64Array()
var cell_start: PackedInt32Array = PackedInt32Array()
var cell_items: PackedInt32Array = PackedInt32Array()


static func build(from: Maze, thickness: float) -> MazeWalls:
	var walls := MazeWalls.new()
	walls.maze = from
	walls.width = from.width
	walls.height = from.height
	walls.half_thickness = thickness / 2.0
	walls._merge_vertical(from, walls.half_thickness)
	walls._merge_horizontal(from, walls.half_thickness)
	walls._build_cell_table()
	return walls


## Kopya döner (bellek ayırır): test ve çizim içindir, tick içinde diziler doğrudan okunur.
func walls_in_cell(x: int, y: int) -> PackedInt32Array:
	var cell := y * width + x
	return cell_items.slice(cell_start[cell], cell_start[cell + 1])


func _add_rect(x0: float, y0: float, x1: float, y1: float) -> void:
	min_x.append(x0)
	min_y.append(y0)
	max_x.append(x1)
	max_y.append(y1)
	count += 1


func _merge_vertical(maze: Maze, half: float) -> void:
	for x in width + 1:
		var run_start := -1
		# height satırı nöbetçidir: açık kalan son koşu orada kapanır.
		for y in height + 1:
			var solid := y < height and maze.has_vertical_wall(x, y)
			if solid and run_start < 0:
				run_start = y
			elif not solid and run_start >= 0:
				_add_rect(x - half, run_start - half, x + half, y + half)
				run_start = -1


func _merge_horizontal(maze: Maze, half: float) -> void:
	for y in height + 1:
		var run_start := -1
		for x in width + 1:
			var solid := x < width and maze.has_horizontal_wall(x, y)
			if solid and run_start < 0:
				run_start = x
			elif not solid and run_start >= 0:
				_add_rect(run_start - half, y - half, x + half, y + half)
				run_start = -1


func _build_cell_table() -> void:
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(width * height)
	for i in width * height:
		buckets[i] = PackedInt32Array()
	for wall in count:
		# Dikdörtgenin pozitif alanla örtüştüğü hücre aralığı, ızgaraya kırpılmış.
		var first_x := maxi(floori(min_x[wall]), 0)
		var last_x := mini(ceili(max_x[wall]) - 1, width - 1)
		var first_y := maxi(floori(min_y[wall]), 0)
		var last_y := mini(ceili(max_y[wall]) - 1, height - 1)
		for y in range(first_y, last_y + 1):
			for x in range(first_x, last_x + 1):
				buckets[y * width + x].append(wall)

	cell_start.resize(width * height + 1)
	for i in width * height:
		cell_start[i] = cell_items.size()
		cell_items.append_array(buckets[i])
	cell_start[width * height] = cell_items.size()
