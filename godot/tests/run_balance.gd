extends SceneTree
## Run balancing (LEVEL_DESIGN.md §7): whole Market Street runs, headless, with the same rules
## as the game (Course, RunState, Rewards, Practice Kitchen Rest). Bots from balance_runner.gd:
##   simple = random cards, random path, random reward (a new player)
##   smart  = RivalAI on Apis's side, rests when hurt, takes rewards its recipes use
## Prints win rate, where runs die, Confidence entering each fight and the deck at Bruno.
## Changes nothing; tune the .tres files and the RunDirector node.
## Run (headless):
##   godot --headless --path godot --script res://tests/run_balance.gd            300 runs per bot
##   godot --headless --path godot --script res://tests/run_balance.gd -- n=100
## Levers to try without touching data: hp=150 (Apis max Confidence), conf=0.8 (rival Confidence ×),
## rest=0.5 (Practice Kitchen Rest share), win_heal=10 (Confidence after each win, e.g. Second Wind),
## dmg=0.6 (rival Pressure ×, Duel option rival_pressure).
## Per rival: tony=0.7/45 sets that rival's pressure_scale / Confidence (either part may be empty: tony=/45).
## -- grid  runs a fixed set of lever combinations and prints one line per bot each.

const Bots := preload("res://tests/balance_runner.gd")
## Same tuning as the RunDirector node in main.tscn (keep in step).
const REST_FRACTION := 0.3
const KITCHEN_CHANCE := 1.0
const BUILD_WEIGHT := 2.0
const ELITE_BOOK_CHANCE := 0.33
const ELITE_TOOLS := 2
## Smart bot: take the Practice Kitchen when Confidence is below this share of the max.
const SMART_REST_BELOW := 0.75

var lever := {hp = Duel.PLAYER_CONFIDENCE, conf = 1.0, rest = REST_FRACTION, win_heal = 0, dmg = 1.0}
## Per-rival overrides from the command line: id -> [pressure_scale or -1, Confidence or -1].
var per := {}
## Targets (LEVEL_DESIGN.md §7).
const TARGETS := "targets: smart wins the run 70-80% · simple reaches Bruno ~50%, wins 15-25% · Confidence at Bruno 60-70"


func _initialize() -> void:
	var n := 300
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.get_slice("=", 1))
	for a in OS.get_cmdline_user_args():
		if "=" in a and a.get_slice("=", 0) in lever:
			lever[a.get_slice("=", 0)] = float(a.get_slice("=", 1))
		elif "=" in a and not a.begins_with("n=") and GameDB.enemy(a.get_slice("=", 0)) != null:
			var v := a.get_slice("=", 1)
			per[a.get_slice("=", 0)] = [float(v.get_slice("/", 0)) if v.get_slice("/", 0) != "" else -1.0,
					int(v.get_slice("/", 1)) if v.get_slice("/", 1) != "" else -1]
	if OS.get_cmdline_user_args().has("grid"):
		_grid(n)
		quit()
		return
	print("Market Street runs (%d per bot), levers %s, per rival %s\n%s\n" % [n, lever, per, TARGETS])
	for bot in ["simple", "smart"]:
		_report(bot, _runs(bot, n))
	quit()


## One line per lever set: run win %, reached Bruno %, Confidence entering Bruno, per bot.
func _grid(n: int) -> void:
	print("Lever grid (%d runs per bot each)\n%s" % [n, TARGETS])
	var sets := [
		{}, {hp = 150, conf = 0.8}, {dmg = 0.6}, {dmg = 0.6, conf = 0.85},
		{dmg = 0.6, conf = 0.75}, {dmg = 0.5, conf = 0.75}, {dmg = 0.6, conf = 0.75, rest = 0.4},
		{dmg = 0.7, conf = 0.7, hp = 130}, {dmg = 0.6, conf = 0.75, win_heal = 8},
	]
	var base := lever.duplicate()
	for set: Dictionary in sets:
		lever = base.duplicate()
		lever.merge(set, true)
		var line := "%-28s" % str(set)
		for bot in ["simple", "smart"]:
			var st := _runs(bot, n)
			var at_boss := float(st.conf_in.get("bruno", 0)) / maxi(1, st.fights_in.get("bruno", 0))
			line += "  %s: win %3d%% boss %3d%% conf@Bruno %3.0f" % [bot, roundi(100.0 * st.wins / n),
					roundi(100.0 * st.reached_boss / n), at_boss]
		print(line)


func _runs(bot: String, n: int) -> Dictionary:
	var st := {runs = n, wins = 0, reached_boss = 0, died_to = {}, conf_in = {}, fights_in = {}, conf_loss = {},
			deck_at_boss = 0, books_at_boss = 0, tools_at_boss = 0, rests = 0, turns = 0, fights = 0, rep_at_boss = {}, turns_by = {}, sw_heal = 0, sw_wins = 0}
	var course_def := GameDB.course("market_street")
	for s in range(1, n + 1):
		var run := RunState.start(int(lever.hp))
		var course := Course.start(course_def, s)
		var rng := SeededRng.stream(s, "rewards")
		var choice := SeededRng.stream(s, "bot_choice")
		var fight_no := 0
		while not course.done() and not run.over:
			var opts := course.options()
			var o := course.choose(_pick_option(bot, opts, run, choice))
			if Course.is_fight(o):
				var enemy: EnemyDef = GameDB.enemy(o.enemy).duplicate()
				if per.has(o.enemy):
					if per[o.enemy][0] >= 0:
						enemy.pressure_scale = per[o.enemy][0]
					if per[o.enemy][1] >= 0:
						enemy.confidence = per[o.enemy][1]
				enemy.confidence = roundi(enemy.confidence * lever.conf)
				if o.kind == "boss":
					st.reached_boss += 1
					st.deck_at_boss += run.deck.size()
					st.books_at_boss += run.books.size()
					st.tools_at_boss += run.tools.size()
					var rep := run.reputation()
					st.rep_at_boss[rep] = st.rep_at_boss.get(rep, 0) + 1
				st.conf_in[o.enemy] = st.conf_in.get(o.enemy, 0) + run.confidence
				st.fights_in[o.enemy] = st.fights_in.get(o.enemy, 0) + 1
				fight_no += 1
				var before := run.confidence
				var d := run.new_duel(enemy, {seed = s * 100 + fight_no, rival_pressure = lever.dmg})
				_play(d, bot, SeededRng.new(s * 7919 + fight_no))
				st.turns += d.turn
				st.turns_by[o.enemy] = st.turns_by.get(o.enemy, 0) + d.turn
				st.fights += 1
				if d.phase == "won" and d.win_heal() > 0:
					st.sw_heal += mini(d.win_heal(), run.max_confidence - d.player.confidence)
					st.sw_wins += 1
				run.finish_duel(d)
				if run.over:
					st.died_to[o.enemy] = st.died_to.get(o.enemy, 0) + 1
					break
				st.conf_loss[o.enemy] = st.conf_loss.get(o.enemy, 0) + (before - run.confidence)
				run.heal(int(lever.win_heal))
				if not enemy.boss:
					_take_reward(bot, run, enemy, rng, choice)
					if o.kind == "elite":
						# Elite Kitchen Tool (pick 1 of 2): both bots take one (any tool helps).
						var tools := Rewards.tool_offer(run, rng, ELITE_TOOLS)
						if not tools.is_empty():
							run.add_tool(tools[choice.index(tools.size())].id)
						var book := Rewards.book_drop(run, rng, ELITE_BOOK_CHANCE)
						if book != "":
							run.add_book(book)
			elif o.kind == "practice":
				run.rest(lever.rest)
				st.rests += 1
		if course.done() and not run.over:
			st.wins += 1
	return st


## Path choice. Simple: any card. Smart: Practice Kitchen when hurt, otherwise anything but it
## (Shop and Event do nothing yet, so this mirrors "save the rest for when you need it").
func _pick_option(bot: String, opts: Array[Dictionary], run: RunState, rng: SeededRng) -> int:
	if opts.size() == 1:
		return 0
	if bot == "smart":
		var hurt := run.confidence < run.max_confidence * SMART_REST_BELOW
		for i in opts.size():
			if (opts[i].kind == "practice") == hurt:
				return i
	return rng.index(opts.size())


## Simple: a random card. Smart: the offered card the most mastered recipes use (skip if none).
func _take_reward(bot: String, run: RunState, enemy: EnemyDef, rng: SeededRng, choice: SeededRng) -> void:
	var offer := Rewards.card_offer(run, enemy, rng, 3, KITCHEN_CHANCE, BUILD_WEIGHT)
	if offer.is_empty():
		return
	if bot == "simple":
		run.add_card(offer[choice.index(offer.size())].card)
		return
	var best: CardDef = null
	var best_uses := 0
	for o in offer:
		var uses := Almanac.uses_of(o.card, run.recipes()).size()
		if uses > best_uses or (uses == best_uses and best != null and o.kitchen):
			best = o.card
			best_uses = uses
	if best:
		run.add_card(best)


func _play(d: Duel, bot: String, rng: SeededRng) -> void:
	var safety := 0
	while not d.over() and safety < 60:
		safety += 1
		if bot == "smart":
			Bots._smart_turn(d)
		else:
			Bots._simple_turn(d, rng)
		if d.over():
			break
		d.end_turn()
		d.run_enemy_turn()


func _report(bot: String, st: Dictionary) -> void:
	var n: int = st.runs
	print("== %s bot: wins the run %d%%, reaches Bruno %d%%, avg duel %.1f turns, Practice rests %.1f per run" % [
			bot, roundi(100.0 * st.wins / n), roundi(100.0 * st.reached_boss / n),
			float(st.turns) / maxi(1, st.fights), float(st.rests) / n])
	print("   Second Wind: on %d%% of won fights, %.1f Confidence restored per run" % [
			roundi(100.0 * st.sw_wins / maxi(1, st.fights)), float(st.sw_heal) / n])
	for id in ["tony", "rosa", "marco", "elodie", "bruno"]:
		var met: int = st.fights_in.get(id, 0)
		if met == 0:
			continue
		var died: int = st.died_to.get(id, 0)
		var survived := met - died
		print("   %-7s met %3d  · Confidence in %5.1f  · %4.1f turns  · lost on a win %5.1f  · runs ended here %3d (%d%% of fights)" % [
				id, met, float(st.conf_in.get(id, 0)) / met, float(st.turns_by.get(id, 0)) / met,
				float(st.conf_loss.get(id, 0)) / maxi(1, survived), died, roundi(100.0 * died / met)])
	if st.reached_boss > 0:
		var r: int = st.reached_boss
		print("   at Bruno: deck %.1f cards, %.1f books, %.1f Kitchen Tools, Reputation %s" % [
				float(st.deck_at_boss) / r, float(st.books_at_boss) / r, float(st.tools_at_boss) / r,
				str(st.rep_at_boss)])
	print("")
