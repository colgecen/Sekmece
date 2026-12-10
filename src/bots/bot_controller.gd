class_name BotController
extends RefCounted
## Tek botun beyni (BOTS §2): düşünme tick'lerinde hedef, atış ve yol seçer; her tick klasik
## kontrolle (dön, ileri, geri, ateş) bunu uygular. Kule gövdeye bağlıdır: nişan için döner.

## Aradığı atışı bu sürede tutturamazsa vazgeçer (tick).
const AIM_PATIENCE: int = 180
## Bundan yakın rakibe daha fazla sokulmaz (hücre).
const PERSONAL_SPACE: float = 0.7
## Yol noktasına bu kadar yaklaşınca varmış sayılır.
const ARRIVE: float = 0.08
## Bu açıdan küçük sapmada yürür, büyükse önce döner (radyan).
const DRIVE_CONE: float = 0.6
## Takılma denetimi penceresi (tick) ve bu pencerede en az yol (hücre).
const STUCK_WINDOW: int = 90
const STUCK_DISTANCE: float = 0.12
## Takılınca geri çekilme süresi (tick).
const UNSTICK_TICKS: int = 45
## Bu kadar denetim penceresi boyunca ne yürüyen ne ateş eden bot yer değiştirir (yaklaşık 4 sn).
const IDLE_WINDOWS: int = 5
## Reddedilen ya da tutturulamayan atıştan sonra bu süre nişan aranmaz, yürünür (tick).
const AIM_BACKOFF: int = 90
## Bundan yavaş rakip kıpırdamıyor sayılır (hücre/sn); bu kadar tick öyle kalırsa "duruyor".
const STILL_SPEED: float = 0.3
const STILL_TICKS: int = 240
## Makineli yalnız yolu bundan kısa rakibe boşaltılır (hücre adımı).
const GATLING_RANGE: int = 4
## Bomba rakibe bu kadar yaklaşınca, atana ise bundan uzaktaysa patlatılır (hücre).
const FRAG_NEAR_TARGET: float = 0.9
const FRAG_SAFE_SELF: float = 1.8
## Uzaktan füze rakibe bu kadar yaklaşınca patlatılır; atana bundan yakınken patlatılmaz.
const RC_NEAR_TARGET: float = 0.3
const RC_SAFE_SELF: float = 0.8
## Füzeyi yönetmeyen (Zor olmayan) bot onu bu kadar tick sonra patlatır.
const RC_BLIND_TICKS: int = 60
## Matkaplı bot bundan yakın rakibin üstüne döner (hücre).
const DRILL_ENGAGE: float = 1.2
## Rakibin matkabından bu uzaklığa kadar kaçılır (hücre).
const DRILL_FEAR: float = 1.3
## Silahsız bot yolu bundan kısa kutuya yönelir (hücre adımı).
const CRATE_RANGE: int = 5

var index: int = 0
var profile: BotProfile
## Kovalanan rakip; yoksa -1.
var target: int = -1

var _rng: Pcg32
# Atış çözümü (hatasız açı); NAN yok. Hata çözüm ilk bulunduğunda bir kez çekilir.
var _aim: float = NAN
var _aim_error: float = 0.0
var _aim_since: int = 0
var _scan: int = 0
var _search_turn: bool = false
var _no_aim_until: int = 0
# Rakibe yol uzunluğu (hücre adımı) ve hiçbir şey yapılmadan geçen denetim penceresi sayısı.
var _steps: int = 0
var _idle_windows: int = 0
# Rakibin kıpırdamaya en son ara verdiği tick ve hangi rakip.
var _still_since: int = 0
var _watched: int = -1
var _wait_to_fire: int = 0
var _goal_x: float = NAN
var _goal_y: float = NAN
# Şu anki yol noktası bir kutuya mı gidiyor.
var _fetching: bool = false
var _cell: Vector2i = Vector2i(-1, -1)
var _pause: int = 0
var _unstick: int = 0
var _unstick_turn: int = 1
# Kurtulma manevrasının yönü; her seferinde değişir (arkası duvarsa ileri dener).
var _unstick_thrust: int = 1
var _drive_ticks: int = 0
var _window_x: float = 0.0
var _window_y: float = 0.0
# Kaçınma: kalan tick ve uygulanan hareket; ve kaçınma olmasa yapılacak hareket.
var _dodge: int = 0
var _dodge_turn: int = 0
var _dodge_thrust: int = 0
# Tehdidin ilk görüldüğü tick (-1: tehdit yok).
var _threat_since: int = -1
# Bu tehdit anında kaçınılacak mı (başkasının mermisinde zar atılır).
var _will_dodge: bool = true
# Bu tick'te lazer bilerek bırakıldı (iptal sayılmasın).
var _released: bool = false
var _planned_turn: int = 0
var _planned_thrust: int = 0


func _init(tank_index: int, bot_profile: BotProfile, rng: Pcg32) -> void:
	index = tank_index
	profile = bot_profile
	_rng = rng
	_unstick_turn = 1 if rng.next_bounded(2) == 0 else -1


## Bu tick'in girdisini `frame` içine yazar.
func update(sim: Simulation, squad: BotSquad, frame: InputFrame) -> void:
	_clear(frame)
	_released = false
	var tank := sim.tanks[index]
	if not tank.alive:
		return
	# Botlar aynı tick'te düşünmesin diye sıraları kaydırılır.
	if (sim.tick + index) % profile.think_period == 0:
		_think(sim, squad)
	if _wait_to_fire > 0:
		_wait_to_fire -= 1
	_watch_for_stuck(sim, tank)
	if tank.weapon == Weapon.Kind.RC and tank.remote >= 0:
		_pilot_missile(sim, squad, tank, frame)
		return
	if _unstick > 0:
		_unstick -= 1
		frame.thrust = _unstick_thrust
		frame.turn = _unstick_turn
	elif not is_nan(_aim):
		_aim_and_fire(sim, squad, tank, frame)
	elif _pause > 0:
		_pause -= 1
	else:
		_drive(sim, tank, frame)
	_planned_turn = frame.turn
	_planned_thrust = frame.thrust
	if _released:
		# Işın bu tick'in hareketinden sonra atılır: denetlenen poz bozulmasın.
		frame.turn = 0
		frame.thrust = 0
	elif _dodge > 0:
		_dodge -= 1
		frame.turn = _dodge_turn
		frame.thrust = _dodge_thrust
	elif tank.shield_ticks == 0 and _flee_drill(sim, tank, frame):
		pass
	elif tank.drill_ticks > 0:
		_use_drill(sim, tank, frame)
	if tank.weapon == Weapon.Kind.FRAG and tank.remote >= 0:
		_detonate_bomb(sim, tank, frame)
	# Çözümü kaybolan lazer nişanı ateşlenmeden bırakılır.
	if tank.charging and not frame.fire and is_nan(_aim) and not _released:
		frame.cancel = true
	if frame.thrust != 0:
		_drive_ticks += 1
	if frame.fire:
		_idle_windows = 0


## Yakında matkaplı rakip varsa ondan uzağa sürer; true döner.
func _flee_drill(sim: Simulation, tank: TankState, frame: InputFrame) -> bool:
	for other in sim.tanks.size():
		var enemy := sim.tanks[other]
		if other == index or not enemy.alive or enemy.drill_ticks <= 0:
			continue
		var dx := enemy.x - tank.x
		var dy := enemy.y - tank.y
		if dx * dx + dy * dy > DRILL_FEAR * DRILL_FEAR:
			continue
		# Rakip öndeyse geri, arkadaysa ileri.
		frame.thrust = -1 if absf(angle_difference(tank.angle, atan2(dy, dx))) < PI / 2.0 else 1
		return true
	return false


## Hedef yakındaysa (duvar ardında olsa da) namluyu ona çevirip sokulur.
func _use_drill(sim: Simulation, tank: TankState, frame: InputFrame) -> void:
	if target < 0 or not sim.tanks[target].alive:
		return
	var dx := sim.tanks[target].x - tank.x
	var dy := sim.tanks[target].y - tank.y
	var gap := sqrt(dx * dx + dy * dy)
	if gap > DRILL_ENGAGE:
		return
	var off := angle_difference(tank.angle, atan2(dy, dx))
	frame.turn = 0
	if absf(off) > 0.05:
		frame.turn = 1 if off > 0.0 else -1
	frame.thrust = 1 if absf(off) < DRIVE_CONE and gap > sim.drill.start + sim.drill.length else 0


static func _clear(frame: InputFrame) -> void:
	frame.move_x = 0
	frame.move_y = 0
	frame.turn = 0
	frame.thrust = 0
	frame.fire = false
	frame.fire_pressed = false
	frame.aim_angle = NAN
	frame.cancel = false


func _think(sim: Simulation, squad: BotSquad) -> void:
	_watch_bullets(sim, squad)
	target = _nearest_opponent(sim, squad)
	if target < 0:
		_aim = NAN
		_goal_x = NAN
		return
	_watch_target(sim)
	_find_shot(sim, squad)
	_plan_move(sim, squad)


## Niyet edilen hareket vurulacaksa en güvenli harekete geçer (BOTS §2.1-2.2).
func _watch_bullets(sim: Simulation, squad: BotSquad) -> void:
	_dodge = 0
	var tank := sim.tanks[index]
	if tank.shield_ticks > 0 or tank.frozen:
		return
	var dodger := squad.dodger
	var horizon := profile.dodge_horizon
	dodger.collect(sim, squad.forecast, index, horizon, squad.grace)
	var planned := INF
	if dodger.count > 0:
		planned = dodger.time_to_hit(sim, index, _planned_turn, _planned_thrust)
	if planned == INF:
		_threat_since = -1
		return
	# Başkasının mermisini fark etmek de zaman ister (atış tepkisinin yarısı); kendi attığını
	# zaten bilir.
	if _threat_since < 0:
		_threat_since = sim.tick
		_will_dodge = _rng.next_float() < profile.dodge_chance
	@warning_ignore("integer_division")
	var notice := profile.reaction_ticks / 2
	if not dodger.has_own and (not _will_dodge or sim.tick - _threat_since < notice):
		return
	dodger.choose(sim, index)
	_dodge = profile.think_period
	_dodge_turn = dodger.turn
	_dodge_thrust = dodger.thrust


## Labirent yoluyla en yakın canlı rakip.
func _nearest_opponent(sim: Simulation, squad: BotSquad) -> int:
	var me := sim.tanks[index]
	var from := BotSquad.cell_of(sim, me.x, me.y)
	var best := -1
	var best_distance := 0
	for other in sim.tanks.size():
		if other == index or not sim.tanks[other].alive:
			continue
		var steps := squad.field_to(sim, other).distance(from)
		if best < 0 or steps < best_distance:
			best = other
			best_distance = steps
	return best


## Önce eldeki çözümü, sonra doğrudan açıyı, sonra taramadan birkaç açıyı dener.
func _find_shot(sim: Simulation, squad: BotSquad) -> void:
	var me := sim.tanks[index]
	var other := sim.tanks[target]
	if sim.tick < _no_aim_until or not _wants_to_shoot(sim, squad, me):
		_aim = NAN
		return
	# Güdümlü füze yolunu kendi bulur: nişan gerekmez.
	if me.weapon == Weapon.Kind.HOMING or me.weapon == Weapon.Kind.RC:
		_take_aim(sim, me.angle)
		_aim_error = 0.0
		return
	var direct := atan2(other.y - me.y, other.x - me.x)
	if not is_nan(_aim) and _hits(squad, me, other, _aim):
		return
	# Yeni çözüm iki düşünmede bir aranır: atış taraması düşünmenin en pahalı işidir.
	_search_turn = not _search_turn
	if not _search_turn:
		_aim = NAN
		return
	if _hits(squad, me, other, direct):
		_take_aim(sim, direct)
		return
	var angles := roundi(TAU / squad.scan_step)
	for i in squad.rays_per_think:
		_scan = (_scan + 1) % angles
		# 1, -1, 2, -2, ...: doğrudan açıya yakın olanlar önce (az dönmek yeter).
		@warning_ignore("integer_division")
		var steps := (_scan + 1) / 2
		var offset := steps * squad.scan_step * (1 if _scan % 2 == 1 else -1)
		if _hits(squad, me, other, direct + offset):
			_take_aim(sim, direct + offset)
			return
	_aim = NAN


## Eldeki silaha göre şimdi atış aramaya değer mi.
func _wants_to_shoot(sim: Simulation, squad: BotSquad, me: TankState) -> bool:
	var from := BotSquad.cell_of(sim, me.x, me.y)
	match me.weapon:
		Weapon.Kind.NONE:
			return sim.bullets.owned_by(index) < profile.bullets_out
		Weapon.Kind.GATLING:
			return squad.field_to(sim, target).distance(from) <= GATLING_RANGE
		Weapon.Kind.FRAG:
			return me.remote < 0
		Weapon.Kind.RC:
			# Donuk kalacağı için yalnız tehdit yokken.
			return me.remote < 0 and _dodge == 0
	return true


func _hits(squad: BotSquad, me: TankState, other: TankState, angle: float) -> bool:
	if me.weapon == Weapon.Kind.LASER:
		return squad.finder.laser_reaches(me, other, angle)
	return squad.finder.reaches(
		me, other, angle, profile.predict_bounces, squad.shot_time, profile.lead
	)


func _take_aim(sim: Simulation, angle: float) -> void:
	if is_nan(_aim):
		_aim_since = sim.tick
		_aim_error = _gaussian() * profile.aim_error
	_aim = angle
	_pause = 0


## Çözüme döner; tepki süresi dolup hizalanınca ve atış kendine dönmüyorsa ateş eder.
func _aim_and_fire(sim: Simulation, squad: BotSquad, tank: TankState, frame: InputFrame) -> void:
	var off := angle_difference(tank.angle, _aim + _aim_error)
	if absf(off) > squad.turn_step * 0.5:
		frame.turn = 1 if off > 0.0 else -1
	var laser := tank.weapon == Weapon.Kind.LASER
	if laser:
		# Tuş basılı: nişan çizgisi açık, bırakınca ateşlenecek.
		frame.fire = true
		frame.fire_pressed = not tank.charging
	if sim.tick - _aim_since > AIM_PATIENCE:
		_give_up_aim(sim)
		return
	var aligned := absf(off) <= maxf(squad.aim_tolerance, squad.turn_step)
	if not aligned or sim.tick - _aim_since < profile.reaction_ticks:
		return
	match tank.weapon:
		Weapon.Kind.NONE:
			_shoot_bullet(sim, squad, tank, frame)
		Weapon.Kind.LASER:
			_release_laser(sim, squad, tank, frame)
		Weapon.Kind.GATLING:
			# Basılı tutulur; çözüm sürdükçe nişan da sürer.
			frame.fire = true
			_aim_since = sim.tick - profile.reaction_ticks
		_:
			frame.fire = true
			frame.fire_pressed = true
			_aim = NAN


func _shoot_bullet(sim: Simulation, squad: BotSquad, tank: TankState, frame: InputFrame) -> void:
	if _wait_to_fire > 0 or tank.cooldown > 0 or sim.bullets.owned_by(index) >= profile.bullets_out:
		return
	# Hata payıyla birlikte, gerçekten atılacak açı denetlenir.
	if (
		squad.finder.is_safe(tank, tank.angle, profile.self_check_time)
		or _sure_hit(sim, squad, tank)
	):
		frame.fire = true
		frame.fire_pressed = true
		_wait_to_fire = sim.gun.interval_ticks + profile.reaction_ticks
		_aim = NAN
	else:
		# Aynı yerden aynı çözüm yine bulunurdu: önce yer değiştir.
		_give_up_aim(sim)


## Epeydir duran rakibi bu açıyla vuracak mermi rakipte biter: sonrasında nereye döneceği
## önemsizdir. Nişan almak için kısa süre duran rakip sayılmaz.
func _sure_hit(sim: Simulation, squad: BotSquad, tank: TankState) -> bool:
	if sim.tick - _still_since < STILL_TICKS:
		return false
	return squad.finder.reaches(
		tank, sim.tanks[target], tank.angle, profile.predict_bounces, squad.shot_time, 0.0
	)


func _watch_target(sim: Simulation) -> void:
	var other := sim.tanks[target]
	if target != _watched or other.vx * other.vx + other.vy * other.vy > STILL_SPEED * STILL_SPEED:
		_watched = target
		_still_since = sim.tick


func _give_up_aim(sim: Simulation) -> void:
	_aim = NAN
	_no_aim_until = sim.tick + AIM_BACKOFF


## Gövdenin şu anki açısı hedefi buluyorsa tuşu bırakır (ışın atılır).
func _release_laser(sim: Simulation, squad: BotSquad, tank: TankState, frame: InputFrame) -> void:
	if not tank.charging:
		return
	# Easy gelişigüzel bırakır; diğerleri gerçekten atılacak ışını denetler.
	var good := squad.finder.laser_reaches(tank, sim.tanks[target], tank.angle)
	if good or profile.name == "easy":
		frame.fire = false
		frame.fire_pressed = false
		_released = true
		_aim = NAN


## Uzaktan füze: Zor yol alanıyla sürer; diğerleri kör atıp patlatır. Tank bu sırada donuktur.
func _pilot_missile(sim: Simulation, squad: BotSquad, tank: TankState, frame: InputFrame) -> void:
	var slot := sim.specials.slot_of(tank.remote)
	if slot < 0:
		return
	var at_x := sim.specials.x[slot]
	var at_y := sim.specials.y[slot]
	var from_self := Vector2(at_x - tank.x, at_y - tank.y).length()
	if profile.name != "hard" or target < 0 or not sim.tanks[target].alive:
		if sim.specials.age[slot] >= RC_BLIND_TICKS and from_self > RC_SAFE_SELF:
			_press(frame)
		return
	var other := sim.tanks[target]
	if Vector2(other.x - at_x, other.y - at_y).length() < RC_NEAR_TARGET:
		if from_self > RC_SAFE_SELF:
			_press(frame)
			return
	var cell := BotSquad.cell_of(sim, at_x, at_y)
	var field := squad.field_to(sim, target)
	var goal_x := other.x
	var goal_y := other.y
	if field.distance(cell) > 0:
		var next := field.next_cell(cell)
		goal_x = next.x + 0.5
		goal_y = next.y + 0.5
	var heading := atan2(sim.specials.vy[slot], sim.specials.vx[slot])
	var off := angle_difference(heading, atan2(goal_y - at_y, goal_x - at_x))
	if absf(off) > 0.05:
		frame.turn = 1 if off > 0.0 else -1


## Havadaki bomba rakibin yanındaysa ve kendinden uzaksa patlatılır.
func _detonate_bomb(sim: Simulation, tank: TankState, frame: InputFrame) -> void:
	var slot := sim.specials.slot_of(tank.remote)
	if slot < 0 or target < 0:
		return
	var other := sim.tanks[target]
	var at := Vector2(sim.specials.x[slot], sim.specials.y[slot])
	var near := at.distance_to(Vector2(other.x, other.y)) < FRAG_NEAR_TARGET
	if near and at.distance_to(Vector2(tank.x, tank.y)) > FRAG_SAFE_SELF:
		_press(frame)


static func _press(frame: InputFrame) -> void:
	frame.fire = true
	frame.fire_pressed = true


## Rakibe giden yolda bir sonraki hücre; kesişimlerde bazen durup kollar.
func _plan_move(sim: Simulation, squad: BotSquad) -> void:
	var me := sim.tanks[index]
	var other := sim.tanks[target]
	var cell := BotSquad.cell_of(sim, me.x, me.y)
	var field := squad.field_to(sim, target)
	_steps = field.distance(cell)
	var goal := Vector2(other.x, other.y)
	var crate := _crate_to_fetch(sim, squad, me, cell)
	_fetching = crate >= 0
	if _fetching:
		field = squad.field_to_crate(sim, crate)
		goal = Vector2(sim.pickups.x[crate], sim.pickups.y[crate])
	if field.distance(cell) <= 0:
		_goal_x = goal.x
		_goal_y = goal.y
	else:
		var next := field.next_cell(cell)
		_goal_x = next.x + 0.5
		_goal_y = next.y + 0.5
	if cell != _cell:
		_cell = cell
		var open := sim.walls.maze.links()[cell.y * sim.walls.width + cell.x]
		var ways := (open & 1) + ((open >> 1) & 1) + ((open >> 2) & 1) + ((open >> 3) & 1)
		if ways >= 3 and _rng.next_float() < profile.pause_chance:
			_pause = 24 + _rng.next_bounded(36)


## Silahsız ve korumasızken yol uzaklığı CRATE_RANGE içindeki en yakın kutu; yoksa -1.
func _crate_to_fetch(sim: Simulation, squad: BotSquad, me: TankState, from: Vector2i) -> int:
	if me.weapon != Weapon.Kind.NONE or me.shield_ticks > 0 or me.drill_ticks > 0:
		return -1
	var best := -1
	var best_steps := CRATE_RANGE + 1
	for slot in sim.pickups.count:
		var steps := squad.field_to_crate(sim, slot).distance(from)
		if steps >= 0 and steps < best_steps:
			best = slot
			best_steps = steps
	return best


func _drive(sim: Simulation, tank: TankState, frame: InputFrame) -> void:
	if is_nan(_goal_x) or target < 0:
		return
	var dx := _goal_x - tank.x
	var dy := _goal_y - tank.y
	var length := sqrt(dx * dx + dy * dy)
	var other := sim.tanks[target]
	var gap_x := other.x - tank.x
	var gap_y := other.y - tank.y
	if length < ARRIVE:
		return
	var off := angle_difference(tank.angle, atan2(dy, dx))
	if absf(off) > 0.05:
		frame.turn = 1 if off > 0.0 else -1
	# Yalnız arada duvar yoksa: duvarın öbür yüzündeki rakibe yol uzundur, yürümek gerekir.
	var crowded := (
		not _fetching
		and _steps <= 1
		and gap_x * gap_x + gap_y * gap_y < PERSONAL_SPACE * PERSONAL_SPACE
	)
	if absf(off) < DRIVE_CONE and not crowded:
		frame.thrust = 1


## İlerlemeye çalışıp yerinde sayıyorsa kısa süre geri çekilir.
func _watch_for_stuck(sim: Simulation, tank: TankState) -> void:
	if sim.tick % STUCK_WINDOW != 0:
		return
	var dx := tank.x - _window_x
	var dy := tank.y - _window_y
	@warning_ignore("integer_division")
	var tried := _drive_ticks > STUCK_WINDOW / 2
	var still := dx * dx + dy * dy < STUCK_DISTANCE * STUCK_DISTANCE
	_idle_windows = _idle_windows + 1 if still and not tank.frozen else 0
	if (tried and still) or _idle_windows >= IDLE_WINDOWS:
		_unstick = UNSTICK_TICKS
		_unstick_turn = 1 if _rng.next_bounded(2) == 0 else -1
		_pause = 0
		_idle_windows = 0
		_unstick_thrust = -_unstick_thrust
		# Nişan yasaklanmaz: manevradan sonra yeni yerden hemen aranabilsin.
		_aim = NAN
	_window_x = tank.x
	_window_y = tank.y
	_drive_ticks = 0


## Box-Muller: ortalama 0, sapma 1.
func _gaussian() -> float:
	var u := maxf(_rng.next_float(), 1e-12)
	return sqrt(-2.0 * log(u)) * cos(TAU * _rng.next_float())
