class_name WeaponSystem
extends RefCounted
## Ateş tuşunu tankın silahına yönlendirir (WEAPONS §3). Silahsız tank normal mermi atar.
## Silah sayıları balance.json'dan kurulumda okunur.

var gatling_bullets: int = 0

var _gatling_interval: int = 0
var _gatling_spread: float = 0.0
var _gatling_speed: float = 0.0
var _gatling_life: int = 0
var _gatling_radius: float = 0.0
var _gatling_move_scale: float = 1.0


func _init(config: Config) -> void:
	var hz := config.get_int("sim.tick_hz")
	gatling_bullets = config.get_int("weapons.gatling.bullets")
	_gatling_interval = maxi(roundi(hz / config.get_float("weapons.gatling.rate_hz")), 1)
	_gatling_spread = deg_to_rad(config.get_float("weapons.gatling.spread_deg"))
	_gatling_speed = config.get_float("weapons.gatling.speed")
	_gatling_life = roundi(config.get_float("weapons.gatling.life") * hz)
	_gatling_radius = config.get_float("weapons.gatling.radius")
	_gatling_move_scale = config.get_float("weapons.gatling.move_scale")


## Hareketten önce: ateş ederken yavaşlatan silahlar hız çarpanını belirler.
func prepare(tank: TankState, input: InputFrame) -> void:
	var spraying := tank.weapon == Weapon.Kind.GATLING and (input.fire or input.fire_pressed)
	tank.speed_scale = _gatling_move_scale if spraying else 1.0
	tank.frozen = tank.weapon == Weapon.Kind.RC and tank.remote >= 0


## `alive_at_tick_start`: aynı tick'te vurulan tank da ateşini yapabilsin.
func fire(sim: Simulation, index: int, input: InputFrame, alive_at_tick_start: bool) -> void:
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
		Weapon.Kind.GATLING:
			_gatling(sim, index, input)
		Weapon.Kind.HOMING:
			if input.fire_pressed and sim.specials.launch_homing(sim, index):
				_spend(tank)
		Weapon.Kind.RC:
			_remote(sim, index, input)


## Basılı tutunca nişan, bırakınca atış.
static func _laser(sim: Simulation, index: int, input: InputFrame) -> void:
	var tank := sim.tanks[index]
	if input.fire or input.fire_pressed:
		tank.charging = true
	elif input.cancel:
		tank.charging = false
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


## Basılı tutulurken sabit aralıkla, rastgele sapmalı küçük mermiler.
func _gatling(sim: Simulation, index: int, input: InputFrame) -> void:
	var tank := sim.tanks[index]
	if not (input.fire or input.fire_pressed) or tank.cooldown > 0:
		return
	var angle := tank.turret_angle + (sim.rng.next_float() * 2.0 - 1.0) * _gatling_spread
	sim.gun.shoot_from_muzzle(
		index,
		sim.tanks,
		sim.walls,
		sim.bullets,
		sim.events,
		angle,
		_gatling_speed,
		_gatling_radius,
		_gatling_life
	)
	tank.cooldown = _gatling_interval
	tank.ammo -= 1
	if tank.ammo <= 0:
		_spend(tank)


## Bas: füze at (tank donar). Tekrar bas: patlat. Füze bitince silah da biter.
static func _remote(sim: Simulation, index: int, input: InputFrame) -> void:
	if not input.fire_pressed:
		return
	var slot := sim.specials.slot_of(sim.tanks[index].remote)
	if slot >= 0:
		sim.specials.detonate(sim, slot)
	else:
		sim.specials.launch_remote(sim, index)


## Silah tükendi: normal mermiye dönülür.
static func _spend(tank: TankState) -> void:
	tank.weapon = Weapon.Kind.NONE
	tank.charging = false
