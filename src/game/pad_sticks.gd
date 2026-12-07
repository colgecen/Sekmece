class_name PadSticks
extends RefCounted
## Kolların analog çubuk değerleri ve ölü bölge kuralları (CONTROLS §3).

const DEADZONE: float = 0.25

# aygıt -> eksen değerleri
var _axes: Dictionary = {}


func set_axis(device: int, axis: int, value: float) -> void:
	if not _axes.has(device):
		var fresh := PackedFloat64Array()
		fresh.resize(JOY_AXIS_MAX)
		_axes[device] = fresh
	var values: PackedFloat64Array = _axes[device]
	values[axis] = value
	_axes[device] = values


func forget(device: int) -> void:
	_axes.erase(device)


func clear() -> void:
	_axes.clear()


func value(device: int, axis: int) -> float:
	return _axes[device][axis] if _axes.has(device) else 0.0


## Tek eksen: ölü bölge dışında -1 ya da +1.
func step(device: int, axis: int) -> int:
	var raw := value(device, axis)
	return int(signf(raw)) if absf(raw) > DEADZONE else 0


## Çubuğun yönü (radyan); dairesel ölü bölge içindeyse NAN.
func angle(device: int, x_axis: int, y_axis: int) -> float:
	var x := value(device, x_axis)
	var y := value(device, y_axis)
	if x * x + y * y <= DEADZONE * DEADZONE:
		return NAN
	return atan2(y, x)
