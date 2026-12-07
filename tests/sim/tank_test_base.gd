class_name TankTestBase
extends PhysicsTestBase
## Tank senaryoları için kurulum ve SAT'tan bağımsız gömülme denetimi.

var _corner_x: PackedFloat64Array = PackedFloat64Array([0, 0, 0, 0])
var _corner_y: PackedFloat64Array = PackedFloat64Array([0, 0, 0, 0])


func _physics() -> TankPhysics:
	return TankPhysics.from_config(_config())


func _tank(x: float, y: float, angle: float = 0.0) -> TankState:
	var tank := TankState.new()
	tank.place(x, y, angle)
	return tank


func _frame(thrust: int, turn: int = 0) -> InputFrame:
	var input := InputFrame.new()
	input.thrust = thrust
	input.turn = turn
	return input


## [a, b] parçası dikdörtgenin içine giriyor mu (parametrik dilim kırpma).
func _segment_enters(
	ax: float, ay: float, bx: float, by: float, x0: float, y0: float, x1: float, y1: float
) -> bool:
	# Parçanın sınır kutusu dikdörtgene değmiyorsa kırpmaya gerek yok.
	if maxf(ax, bx) < x0 or minf(ax, bx) > x1 or maxf(ay, by) < y0 or minf(ay, by) > y1:
		return false
	var low := 0.0
	var high := 1.0
	if bx != ax:
		var u := (x0 - ax) / (bx - ax)
		var v := (x1 - ax) / (bx - ax)
		low = maxf(low, minf(u, v))
		high = minf(high, maxf(u, v))
	if by != ay:
		var u := (y0 - ay) / (by - ay)
		var v := (y1 - ay) / (by - ay)
		low = maxf(low, minf(u, v))
		high = minf(high, maxf(u, v))
	return low <= high


## Tank gövdesi (SKIN_TOLERANCE kadar küçültülmüş) herhangi bir duvarla kesişiyor mu?
func _embedded(walls: MazeWalls, tank: TankState) -> bool:
	var hl := _config().get_float("tank.hull_length") / 2.0 - SKIN_TOLERANCE
	var hw := _config().get_float("tank.hull_width") / 2.0 - SKIN_TOLERANCE
	var c := cos(tank.angle)
	var s := sin(tank.angle)
	# Köşeler sırayla: (+,+) (-,+) (-,-) (+,-).
	_corner_x[0] = tank.x + c * hl - s * hw
	_corner_y[0] = tank.y + s * hl + c * hw
	_corner_x[1] = tank.x - c * hl - s * hw
	_corner_y[1] = tank.y - s * hl + c * hw
	_corner_x[2] = tank.x - c * hl + s * hw
	_corner_y[2] = tank.y - s * hl - c * hw
	_corner_x[3] = tank.x + c * hl + s * hw
	_corner_y[3] = tank.y + s * hl - c * hw
	var reach := hl + hw
	for gy in range(floori(tank.y - 0.5), floori(tank.y + 0.5) + 1):
		for gx in range(floori(tank.x - 0.5), floori(tank.x + 0.5) + 1):
			if gx < 0 or gy < 0 or gx >= walls.width or gy >= walls.height:
				continue
			var cell := gy * walls.width + gx
			for k in range(walls.cell_start[cell], walls.cell_start[cell + 1]):
				var w := walls.cell_items[k]
				if (
					walls.min_x[w] > tank.x + reach
					or walls.max_x[w] < tank.x - reach
					or walls.min_y[w] > tank.y + reach
					or walls.max_y[w] < tank.y - reach
				):
					continue
				if _wall_hits_hull(walls, w, tank, hl, hw):
					return true
	return false


func _wall_hits_hull(walls: MazeWalls, w: int, tank: TankState, hl: float, hw: float) -> bool:
	for i in 4:
		var j := (i + 1) % 4
		if _segment_enters(
			_corner_x[i],
			_corner_y[i],
			_corner_x[j],
			_corner_y[j],
			walls.min_x[w],
			walls.min_y[w],
			walls.max_x[w],
			walls.max_y[w]
		):
			return true
	# Duvar tümüyle gövdenin içinde kalmış olabilir.
	var mx := (walls.min_x[w] + walls.max_x[w]) / 2.0 - tank.x
	var my := (walls.min_y[w] + walls.max_y[w]) / 2.0 - tank.y
	var c := cos(tank.angle)
	var s := sin(tank.angle)
	return absf(mx * c + my * s) < hl and absf(my * c - mx * s) < hw
