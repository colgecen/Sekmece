class_name ArsenalView
extends Node2D
## Silahlarla ilgili görünümler (hücre birimi): kutular ve alınan silahın adı.
## Kutuda ikon yoktur (WEAPONS §1): ne çıktığı alınınca tankın üstünde yazar.

const CRATE_HALF: float = 0.13
const POPUP_TIME: float = 1.0
## Yazının tank merkezinden yüksekliği (hücre).
const POPUP_LIFT: float = 0.34

var _sim: Simulation
var _popups: Array[Label] = []
var _popup_left: PackedFloat64Array = PackedFloat64Array()


## Yeni tur: tank sayısı kadar ad etiketi.
func setup_round(sim: Simulation) -> void:
	_sim = sim
	for label in _popups:
		remove_child(label)
		label.queue_free()
	_popups.clear()
	_popup_left.resize(sim.tanks.size())
	_popup_left.fill(0.0)
	for i in sim.tanks.size():
		var label := Label.new()
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.add_theme_font_override("font", UiTheme.SEMIBOLD)
		label.add_theme_font_size_override("font_size", Tokens.FONT_BODY)
		label.add_theme_color_override("font_color", Tokens.TEXT)
		label.add_theme_color_override("font_outline_color", Tokens.BG)
		label.add_theme_constant_override("outline_size", 4)
		label.visible = false
		add_child(label)
		_popups.append(label)
	queue_redraw()


func on_events(sim: Simulation) -> void:
	for e in sim.events.count:
		if sim.events.type[e] == EventQueue.Type.PICKUP:
			var tank := sim.events.a[e]
			_popups[tank].text = tr(Weapon.KEYS[sim.events.b[e]])
			_popup_left[tank] = POPUP_TIME


func refresh(sim: Simulation, delta: float) -> void:
	_sim = sim
	# Yazı hücre ölçeğiyle büyümesin: ana düğümün ölçeği geri alınır.
	var unscale := Vector2.ONE / global_scale
	for i in _popups.size():
		_popup_left[i] -= delta
		var label := _popups[i]
		label.visible = _popup_left[i] > 0.0 and sim.tanks[i].alive
		if label.visible:
			label.scale = unscale
			var size := label.get_minimum_size() * unscale
			var at := Vector2(sim.tanks[i].x, sim.tanks[i].y - POPUP_LIFT)
			label.position = at - Vector2(size.x / 2.0, size.y)
	queue_redraw()


func popup_text(tank: int) -> String:
	return _popups[tank].text if _popups[tank].visible else ""


func crate_count() -> int:
	return 0 if _sim == null else _sim.pickups.count


func _draw() -> void:
	if _sim == null:
		return
	var pickups := _sim.pickups
	var side := Vector2.ONE * CRATE_HALF * 2.0
	for i in pickups.count:
		var corner := Vector2(pickups.x[i], pickups.y[i]) - side / 2.0
		draw_rect(Rect2(corner, side), Tokens.TEXT_MUTED)
		draw_rect(Rect2(corner, side).grow(-0.025), Tokens.SURFACE_2, false, 0.02)
