extends SceneTree
## Combo Stack rival balance (COMBO_STACK §1.6, §6.7): the calendar's fights with the same rival
## scaling as the game (Season.rival: base Confidence × tier HP × level), bots from balance_runner.gd.
## Prints win %, player turns, Serves and Confidence left per fight, for the smart and simple bot.
## Changes nothing; tune SeasonDirector (easy_hp / even_hp / hard_hp) and Main's Combo Stack group.
## Run (headless):
##   godot --headless --path godot --script res://tests/combo_balance.gd
##   godot --headless --path godot --script res://tests/combo_balance.gd -- n=40 easy=4 even=6 hard=8 lvl=0.12
##   … -- hard_p=1.4 elite_p=1.3 boss_p=1.0      (rival hit multipliers, SeasonDirector *_pressure;
##                                               lvl_p=0.1 = rival_pressure_per_level)
## Targets: duels last 6-8 player turns with 2-3 Serves (smart bot); smart wins Easy ~95 %,
## Even ~85 %, Hard ~65 %, Élodie ~60 %, Bruno ~50 %; the simple bot wins Easy, struggles above.

const Bots := preload("res://tests/balance_runner.gd")
const STARTER: Array = []
## Rough decks at each point of a run in the Combo Stack: the starter plus Market buys that feed
## the books owned (MID = Grill run around Day 3-4, LATE = + Comfort around the Championship).
const MID := ["egg", "egg", "bread", "bread", "tomato", "tomato", "butter", "butter", "quickChop", "deepBreath",
		"beef", "chicken", "garlic", "cheese"]
const LATE := ["egg", "egg", "bread", "bread", "tomato", "tomato", "butter", "butter", "quickChop", "deepBreath",
		"beef", "chicken", "garlic", "cheese", "beef", "stock", "noodles", "flambe"]
## Same defaults as the SeasonDirector node (keep in step).
var hp := {easy = 2.5, even = 5.0, hard = 6.0}
var lvl_scale := 0.15
var mods_col := false
var boss_hp := 4.5
var elite_hp := 9.0
var pressure := {easy = 0.7, even = 1.3, hard = 1.7}
var boss_p := 1.0
var elite_p := 2.3
var lvl_p := 0.0
## s.<Season property>=value from the command line (e.g. s.rival_modifier_level=4).
var season_sets := {}
## deck=starter|mid|late plays every row with that deck (and its books).
## bots=smart,simple,hint picks the bot columns; only=tony runs the rows whose name contains it.
var force_deck := ""


func _initialize() -> void:
	var n := 40
	var bots: Array = ["smart", "simple"]
	var only := ""
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0)
		var v := float(a.get_slice("=", 1))
		if k == "n":
			n = int(v)
		elif k in hp:
			hp[k] = v
		elif k == "elite":
			elite_hp = v
		elif k == "boss":
			boss_hp = v
		elif k.ends_with("_p") and k.trim_suffix("_p") in pressure:
			pressure[k.trim_suffix("_p")] = v
		elif k == "boss_p":
			boss_p = v
		elif k == "elite_p":
			elite_p = v
		elif k == "lvl_p":
			lvl_p = v
		elif k == "bots":
			bots = Array(a.get_slice("=", 1).split(","))
		elif k == "only":
			only = a.get_slice("=", 1)
		elif k == "mods":
			mods_col = true
		elif k == "deck":
			force_deck = a.get_slice("=", 1)
		elif k.begins_with("s."):
			season_sets[k.substr(2)] = v
		elif k == "lvl":
			lvl_scale = v
	var season := Season.start(RunState.new(), 7)
	season.tier_hp = hp
	season.rival_confidence_per_level = lvl_scale
	season.boss_hp = boss_hp
	season.elite_hp = elite_hp
	season.tier_pressure = pressure
	season.boss_pressure = boss_p
	season.elite_pressure = elite_p
	season.rival_pressure_per_level = lvl_p
	for key: String in season_sets:
		season.set(key, int(season_sets[key]) if typeof(season.get(key)) == TYPE_INT else season_sets[key])
	print("Combo Stack rival balance, %d duels per row · tier HP %s · +%d%%/level · hit %s +%d%%/level elite %.2f boss %.2f" % [n, hp,
			roundi(lvl_scale * 100), pressure, roundi(lvl_p * 100), elite_p, boss_p])
	print("target: smart 6-8 turns, 2-3 Serves; wins Easy ~95 · Even ~85 · Hard ~65 · Elodie ~60 · Bruno ~50\n")
	var head := "%-30s %6s" % ["fight", "HP"]
	for bot in bots:
		head += " | %-40s" % (bot + ": win turns serv conf dmg/t hit/t")
	print(head)
	# Grunt rows average GRUNTS different rolled grunts (they differ a lot); named rivals are one fight.
	var fights := [
		["Day 1 tutorial Tony", [{kind = "tutorial", tier = "even", enemy = "tony", level = 1}], STARTER, ["basics"]],
		["Arena L1 Easy", _grunts(season, "easy", 1, 100), STARTER, ["basics"]],
		["Arena L1 Even", _grunts(season, "even", 1, 200), STARTER, ["basics"]],
		["Arena L2 Hard", _grunts(season, "hard", 2, 300), STARTER, ["basics"]],
		["Arena L3 Even (mid deck)", _grunts(season, "even", 3, 400), MID, ["basics", "grill"]],
		["Arena L4 Hard (mid deck)", _grunts(season, "hard", 4, 500), MID, ["basics", "grill"]],
		["Champ L4 Even (late deck)", _grunts(season, "even", 4, 600), LATE, ["basics", "grill", "comfort"]],
		["Champ Elodie Hard (late)", [{kind = "championship", tier = "hard", enemy = "elodie", level = 1}], LATE,
				["basics", "grill", "comfort"]],
		["Champ Bruno Hard (late)", [{kind = "championship", tier = "hard", enemy = "bruno", level = 1}], LATE,
				["basics", "grill", "comfort"]],
	]
	for f: Array in fights:
		if only != "" and not String(f[0]).to_lower().contains(only.to_lower()):
			continue
		var list: Array = f[1]
		if force_deck != "":
			f[2] = {starter = STARTER, mid = MID, late = LATE}[force_deck]
			f[3] = {starter = ["basics"], mid = ["basics", "grill"], late = ["basics", "grill", "comfort"]}[force_deck]
		# Apis at the fight's level (Season: +level_confidence per level, +1 hand at draw_level, +1 Heat
		# at heat_level, one run modifier per level-up). Named Championship rivals: level 5.
		var lvl: int = list[0].get("level", 1) if list[0].has("grunt") or list[0].kind != "championship" else 5
		if mods_col:
			print("    run mods at L%d: %s" % [lvl, _run_mods(lvl)])
		var hp_sum := 0
		var acc := {}
		for bot in bots:
			acc[bot] = {}
		for fight: Dictionary in list:
			var r := season.rival(fight)
			hp_sum += r.enemy.confidence
			var opts := {combo = true, deck = f[2], books = f[3], enemy_deck = r.deck, enemy_modifiers = r.modifiers,
					max_confidence = Duel.PLAYER_CONFIDENCE + season.level_confidence * (lvl - 1),
					player_hand_size = Duel.HAND_SIZE + (1 if lvl >= season.draw_level else 0),
					player_max_heat = Duel.MAX_HEAT + (1 if lvl >= season.heat_level else 0), player_modifiers = _run_mods(lvl)}
			if fight.get("kind") == "tutorial":
				opts.player_opening = season.tutorial_opening
			for bot in bots:
				var st: Dictionary = Bots.run(r.enemy, bot, maxi(1, n / list.size()), opts)
				for key in ["win_pct", "turns", "serves", "conf_left", "dealt_per_turn", "taken_per_turn"]:
					acc[bot][key] = float(acc[bot].get(key, 0.0)) + float(st[key]) / list.size()
		var line := "%-30s %6d" % [f[0], hp_sum / list.size()]
		for bot in bots:
			var a: Dictionary = acc[bot]
			line += " | %-40s" % ("%3d%% %5.1f %4.1f %4.0f %5.0f %5.1f" % [roundi(a.win_pct), a.turns, a.serves, a.conf_left,
					a.dealt_per_turn, a.taken_per_turn])
		print(line)
	quit()


## Run modifiers after the level-ups up to `lvl` (first offer each time; same seed every row).
func _run_mods(lvl: int) -> Dictionary:
	var s := Season.start(RunState.new(), 7)
	for l in range(2, lvl + 1):
		s.level = l
		s.pending_level_ups = 1
		var offer := s.level_up_offer()
		s.take_level_up(offer[0].id if not offer.is_empty() else "")
	return s.run_mods


const GRUNTS := 6


func _grunts(season: Season, tier: String, lvl: int, seed0: int) -> Array:
	var out := []
	for i in GRUNTS:
		out.append(season._grunt_fight("arena", tier, seed0 + i, lvl, PackedStringArray()))
	return out
