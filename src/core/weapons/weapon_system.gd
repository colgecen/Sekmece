class_name WeaponSystem
extends RefCounted
## Ateş tuşunu tankın silahına yönlendirir (WEAPONS §3). Silahsız tank normal mermi atar.


## `alive_at_tick_start`: aynı tick'te vurulan tank da ateşini yapabilsin.
static func fire(sim: Simulation, index: int, input: InputFrame, alive_at_tick_start: bool) -> void:
	var tank := sim.tanks[index]
	if tank.weapon == Weapon.Kind.NONE:
		sim.gun.update(
			index, sim.tanks, input, sim.walls, sim.bullets, sim.events, alive_at_tick_start
		)
		return
	if tank.cooldown > 0:
		tank.cooldown -= 1
	if not alive_at_tick_start:
		return
	match tank.weapon:
		Weapon.Kind.LASER:
			_laser(sim, index, input)
		Weapon.Kind.FRAG:
			_frag(sim, index, input)


## Basılı tutunca nişan, bırakınca atış.
static func _laser(sim: Simulation, index: int, input: InputFrame) -> void:
	var tank := sim.tanks[index]
	if input.fire or input.fire_pressed:
		tank.charging = true
	elif tank.charging:
		sim.laser.fire(sim, index)
		_spend(tank)


## Bas: bomba at. Tekrar bas: patlat. Bomba bitince silah da biter (Specials).
static func _frag(sim: Simulation, index: int, input: InputFrame) -> void:
	if not input.fire_pressed:
		return
	var slot := sim.specials.slot_of(sim.tanks[index].remote)
	if slot >= 0:
		sim.specials.detonate(sim, slot)
	else:
		sim.specials.launch_bomb(sim, index)


## Silah tükendi: normal mermiye dönülür.
static func _spend(tank: TankState) -> void:
	tank.weapon = Weapon.Kind.NONE
	tank.charging = false
