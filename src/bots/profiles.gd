class_name BotProfile
extends RefCounted
## Bir zorluk düzeyinin sayıları (BOTS §1, balance.json `bots.difficulties`), tick ve radyan
## cinsinden.

var name: String = ""
## Atış çözümünü gördükten sonra ateş edebilmesi için geçmesi gereken tick.
var reaction_ticks: int = 0
## Nişan hatasının standart sapması (radyan).
var aim_error: float = 0.0
var predict_bounces: int = 0
## Mermileri bu kadar ileriden görür (sn).
var dodge_horizon: float = 0.0
## İki düşünme arası tick.
var think_period: int = 1
## Havada en çok bu kadar kendi mermisi.
var bullets_out: int = 1
## Hareketli hedefin önüne nişan alma oranı (0 hiç, 1 tam).
var lead: float = 0.0
## Atıştan önce merminin kendine dönüp dönmediğine bu süre boyunca bakar (sn).
var self_check_time: float = 0.0
## Koridor kesişiminde durup kollama olasılığı.
var pause_chance: float = 0.0
## Başkasının mermisinden kaçmaya çalışma olasılığı (kendi mermisinden hep kaçar).
var dodge_chance: float = 1.0


static func from_config(config: Config, difficulty: String) -> BotProfile:
	var profile := BotProfile.new()
	if not config.has_path("bots.difficulties." + difficulty):
		difficulty = config.get_string("bots.default_difficulty")
	var base := "bots.difficulties.%s." % difficulty
	var hz := config.get_int("sim.tick_hz")
	profile.name = difficulty
	profile.reaction_ticks = roundi(config.get_float(base + "reaction") * hz)
	profile.aim_error = deg_to_rad(config.get_float(base + "aim_error_deg"))
	profile.predict_bounces = config.get_int(base + "predict_bounces")
	profile.dodge_horizon = config.get_float(base + "dodge_horizon")
	profile.think_period = maxi(roundi(float(hz) / config.get_int(base + "think_hz")), 1)
	profile.bullets_out = config.get_int(base + "bullets_out")
	profile.lead = config.get_float(base + "lead")
	profile.self_check_time = config.get_float(base + "self_check_time")
	profile.pause_chance = config.get_float(base + "pause_chance")
	profile.dodge_chance = config.get_float(base + "dodge_chance")
	return profile
