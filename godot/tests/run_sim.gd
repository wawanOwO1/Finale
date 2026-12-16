extends SceneTree
## Full calendar run balance (GDD §5.10, audit C4): bots play whole runs with the game's own rules,
## Season (Arena offers, rewards, levels, Market, Bookshop, Practice Kitchen, Championship) and the
## Combo Stack duel, with the tuning read from scenes/main.tscn (SeasonDirector + Main), so the
## numbers follow the Inspector. Measures, does not pass/fail; changes nothing.
##
## Run (headless, ~1-2 s per run):
##   godot --headless --path godot --script res://tests/run_sim.gd
##   … -- n=60 bot=smart pick=even                 one row
##   … -- rows=gdd                                  the GDD §5.10 comparison (default); rows=picks · rows=arena (both) · rows=weak
##   … -- d.even_hp=5 d.hard_tips=130               any SeasonDirector Inspector value (d.<property>=value)
##   … -- s.free_days=4 s.championship_heal=0.4     any Season property (s.<property>=value)
##   … -- verbose=1                                 one line per run
##
## Bots (`bot=`): smart = RivalAI plays Apis (a careful player) · simple = random playable cards,
## serves at 5+ cards (a new player) · mixed = each duel is smart or simple at random (an uneven player).
## Arena pick (`pick=`): easy | even | hard | mix (random tier each day) | push (Hard after a win, Even after a loss).
## Shopping (`shop=`): smart = a second book early, cards that feed owned recipes, removes Quick Chop,
## best card reward · random = random affordable buys and picks · none = never shops, skips rewards.

const Bots := preload("res://tests/balance_runner.gd")
## Main's Combo Stack / cuisine tuning that goes into every duel (same keys as Main._start_duel).
const MAIN_OPTS := {player_flow = "player_flow", weakness_bonus = "weakness_bonus",
		specialty_penalty = "specialty_penalty", weakness_hype = "weakness_hype", stumped_heat = "stumped_heat",
		rival_pressure = "rival_pressure", overcook_cap = "overcook_cap", hold_overcook = "hold_overcook",
		burn_penalty = "burn_penalty", knock_cards = "knock_cards", splash_overcook = "splash_overcook",
		intent_chance = "intent_chance", intent_greedy_chance = "intent_greedy_chance",
		intent_greedy_at = "intent_greedy_at"}
## Smart bot's level-up preference (first one offered wins).
const MOD_PRIORITY: PackedStringArray = ["encore", "prep_cook", "extra_burner", "crowd_favorite", "plating_pro",
		"steady_hands", "mise_master", "hot_pan", "spice_whisperer", "second_wind", "free_move"]
## Smart bot's book order (Grill = big Pressure, Comfort = sustain and the cuisine spread).
const BOOK_ORDER: PackedStringArray = ["grill", "comfort", "bakery"]
const MAX_TURNS := 60

var director := SeasonDirector.new()
var main_props := {}
var season_sets := {}
var verbose := false
## Starting kitchen of every run (`kitchen=`, GDD §5.12).
var kitchen := RunState.START_KITCHEN


func _initialize() -> void:
	var n := 40
	var rows := "gdd"
	var one := {}
	main_props = _scene_props("res://scenes/main.tscn", "Main")
	_apply_scene_props(director, _scene_props("res://scenes/main.tscn", "SeasonDirector"))
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0)
		var v := a.get_slice("=", 1)
		match k:
			"n": n = int(v)
			"rows": rows = v
			"bot", "pick", "shop": one[k] = v
			"kitchen": kitchen = v
			"verbose": verbose = v == "1"
			_:
				if k.begins_with("d.") and k.substr(2) in director:
					# SeasonDirector Inspector values (d.even_hp=5): the same names as in the Inspector.
					var cur = director.get(k.substr(2))
					director.set(k.substr(2), int(v) if typeof(cur) == TYPE_INT else float(v))
					season_sets[k] = v
				elif k.begins_with("s."):
					season_sets[k.substr(2)] = v
	var table: Array = []
	if not one.is_empty():
		table.append({bot = one.get("bot", "smart"), pick = one.get("pick", "even"), shop = one.get("shop", "smart")})
	elif rows == "arena":
		# Arena tuning: every pick for the careful player, plus the uneven and the new player.
		for p in ["easy", "even", "hard", "push"]:
			table.append({bot = "smart", pick = p, shop = "smart"})
		table.append({bot = "mixed", pick = "even", shop = "smart"})
		table.append({bot = "simple", pick = "mix", shop = "random"})
	elif rows == "weak":
		# The uneven and the new player, safe and normal picks.
		for b in ["mixed", "simple"]:
			for p in ["easy", "even"]:
				table.append({bot = b, pick = p, shop = "smart" if b == "mixed" else "random"})
	elif rows == "picks":
		for p in ["easy", "even", "hard", "push"]:
			table.append({bot = "smart", pick = p, shop = "smart"})
	else:
		# GDD §5.10: a strong week vs an uneven week vs a new player.
		table = [{bot = "smart", pick = "push", shop = "smart"}, {bot = "smart", pick = "even", shop = "smart"},
				{bot = "mixed", pick = "even", shop = "smart"}, {bot = "simple", pick = "mix", shop = "random"}]
	var probe := _new_season(1)
	print("Full-run balance, %d runs per row · %d free days · Championship heal %d%% · tier HP %s · hit %s" % [n,
			probe.free_days, roundi(probe.championship_heal * 100), probe.tier_hp, probe.tier_pressure])
	if not season_sets.is_empty():
		print("overrides: %s" % season_sets)
	print("GDD §5.10 targets: strong week (wins most free days) beats Bruno ~70 %; a week with ~half losses ~25 %.\n")
	for row: Dictionary in table:
		_report(row, _play_row(row, n))
	quit()


# ================================================================ one row of runs

func _play_row(row: Dictionary, n: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in n:
		var r := _play_run(row, 1000 + i)
		out.append(r)
		if verbose:
			print("  run %3d  free %d-%d  L%d  deck %2d  books %s  tips %4d  champ %s  %s" % [i, r.free_wins,
					r.free_losses, r.champ_level, r.deck, ",".join(r.books), r.tips_earned, r.champ_conf,
					"CHAMPION" if r.won else "out in round %d" % r.out_round])
	return out


func _new_season(seed_: int) -> Season:
	var run := RunState.start_kitchen(kitchen, int(main_props.get("player_confidence", Duel.PLAYER_CONFIDENCE)))
	run.reputation_threshold = int(main_props.get("reputation_threshold", RunState.REPUTATION_THRESHOLD))
	director.season = null
	director.run_seed = seed_
	var s := director.start(run)
	for key: String in season_sets:
		if key.begins_with("d."):
			continue
		var cur = s.get(key)
		s.set(key, int(season_sets[key]) if typeof(cur) == TYPE_INT else float(season_sets[key]))
	return s


## One whole run. Returns what the report needs.
func _play_run(row: Dictionary, seed_: int) -> Dictionary:
	var s := _new_season(seed_)
	var rng := SeededRng.stream(seed_, "run_sim")
	var res := {won = false, out_round = 0, free_wins = 0, free_losses = 0, tier_games = {}, tier_wins = {},
			champ_level = 0, champ_conf = PackedStringArray(), round_conf_in = [], round_conf_out = [],
			round_won = [], turns = 0, duels = 0, deck = 0, books = PackedStringArray(), tips_earned = 0,
			buys = 0, removals = 0, mods = {}}
	var won_last := true
	var guard := 0
	while s.status == "playing" and guard < 40:
		guard += 1
		while s.pending_level_ups > 0:
			s.take_level_up(_pick_mod(s.level_up_offer(), row, rng))
		var fight := s.forced_fight()
		if fight.is_empty():
			_shop(s, row, rng)
			var offers := s.arena_offers()
			fight = offers[_tier_index(row.pick, won_last, rng)]
		var champ: bool = fight.kind == "championship"
		if champ and s.champ_round == 1 and res.champ_level == 0:
			res.champ_level = s.level
			res.deck = s.run.deck.size()
			res.books = s.run.books.duplicate()
			res.mods = s.run_mods.duplicate()
		s.begin_fight(fight)
		var conf_in := s.run.confidence
		var d := _duel(s, fight, row, rng, seed_)
		res.turns += d.turn
		res.duels += 1
		var won := d.phase == "won"
		var settled := s.settle(d)
		if champ:
			res.round_conf_in.append(conf_in)
			res.round_conf_out.append(d.player.confidence if won else 0)
			res.round_won.append(won)
			res.champ_conf.append("%d>%d" % [conf_in, d.player.confidence if won else 0])
			if not won:
				res.out_round = res.round_won.size()
		elif fight.kind == "arena":
			var t: String = fight.tier
			res.tier_games[t] = int(res.tier_games.get(t, 0)) + 1
			if won:
				res.tier_wins[t] = int(res.tier_wins.get(t, 0)) + 1
				res.free_wins += 1
			else:
				res.free_losses += 1
			won_last = won
		for p in int(settled.get("card_picks", 0)):
			var offer := s.card_offer(d.enemy_def, fight.get("tier", "even"), p)
			var pick := _pick_card(s, offer, row, rng)
			if pick >= 0:
				s.run.add_card(offer[pick].card)
	res.won = s.status == "won"
	res.tips_earned = s.tips_earned
	return res


## Plays one duel to the end with the row's bot, set up the way Main._start_duel does it.
func _duel(s: Season, fight: Dictionary, row: Dictionary, rng: SeededRng, seed_: int) -> Duel:
	var r := s.rival(fight)
	var opts := {combo = true, rival_hp_mult = 1.0, seed = hash("%d_%d_%d" % [seed_, s.day, s.champ_round])}
	for key: String in MAIN_OPTS:
		if main_props.has(MAIN_OPTS[key]):
			opts[key] = main_props[MAIN_OPTS[key]]
	opts.merge(s.duel_opts(r), true)
	s.adjust_opts(opts)
	var d := s.run.new_duel(r.enemy, opts)
	var bot: String = row.bot
	if bot == "mixed":
		bot = "smart" if rng.next() < 0.5 else "simple"
	var duel_rng := SeededRng.new(int(opts.seed) & 0x7FFFFFFF)
	var turns := 0
	while not d.over() and turns < MAX_TURNS:
		turns += 1
		if bot == "hint":
			Bots._hint_turn(d, duel_rng)
		elif bot == "smart":
			Bots._smart_turn(d)
		else:
			Bots._simple_turn(d, duel_rng)
		if d.over():
			break
		d.end_turn()
		d.run_enemy_turn()
	return d


# ================================================================ run choices

func _tier_index(pick: String, won_last: bool, rng: SeededRng) -> int:
	match pick:
		"easy": return 0
		"hard": return 2
		"mix": return rng.index(3)
		"push": return 2 if won_last else 1
	return 1


func _pick_mod(offer: Array[ModifierDef], row: Dictionary, rng: SeededRng) -> String:
	if offer.is_empty():
		return ""
	if row.shop == "smart" and row.bot != "simple":
		for id in MOD_PRIORITY:
			for m in offer:
				if m.id == id:
					return m.id
	return offer[rng.index(offer.size())].id


## Card reward: smart takes the card most of your recipes use (skip if none), random takes any.
func _pick_card(s: Season, offer: Array[Dictionary], row: Dictionary, rng: SeededRng) -> int:
	if offer.is_empty() or row.shop == "none":
		return -1
	if row.shop == "random":
		return rng.index(offer.size())
	var best := -1
	var best_uses := 0
	for i in offer.size():
		var uses := Almanac.uses_of(offer[i].card, s.run.recipes()).size()
		if uses > best_uses:
			best_uses = uses
			best = i
	return best


## A day in town before the Arena.
func _shop(s: Season, row: Dictionary, rng: SeededRng) -> void:
	match row.shop:
		"smart": _shop_smart(s)
		"random": _shop_random(s, rng)


func _shop_smart(s: Season) -> void:
	var run := s.run
	# A second book as soon as it is affordable; a third from Day 5 when Tips are left over.
	var want_book := run.books.size() < 2 or (run.books.size() < 3 and s.day >= 5)
	if want_book:
		for id in BOOK_ORDER:
			if run.has_book(id):
				continue
			for o in s.books_for_sale():
				if o.book.id == id and run.tips >= o.price:
					s.buy_book(id)
			break
	# Saving for the second book: no card buys until it is in.
	var reserve := 0 if run.books.size() >= 2 else 160
	var stock := s.market_stock()
	var order: Array = []
	for i in stock.size():
		var uses := Almanac.uses_of(stock[i].card, run.recipes()).size()
		if not stock[i].sold and uses > 0:
			order.append([uses, i])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var bought := 0
	for o: Array in order:
		if bought >= 2:
			break
		if run.tips - stock[o[1]].price >= reserve and s.buy_card(o[1]):
			bought += 1
	# Thin the deck: Quick Chop and Deep Breath barely matter next to a Serve.
	for id in ["quickChop", "deepBreath"]:
		var c := GameDB.card(id)
		if run.count_card(c) > 0 and run.tips - s.removal_cost() >= reserve and s.can_remove_today():
			s.remove_card(c)
	if run.has_book("comfort") and run.tips >= s.tool_price + 60:
		for t in s.tools_for_sale():
			s.buy_tool(t.id)


func _shop_random(s: Season, rng: SeededRng) -> void:
	if rng.next() < 0.3:
		var books := s.books_for_sale()
		if not books.is_empty():
			var o: Dictionary = books[rng.index(books.size())]
			if s.run.tips >= o.price:
				s.buy_book(o.book.id)
	var stock := s.market_stock()
	for _k in 2:
		var i := rng.index(stock.size())
		if rng.next() < 0.5 and not stock[i].sold and s.run.tips >= stock[i].price:
			s.buy_card(i)


# ================================================================ report

func _report(row: Dictionary, runs: Array[Dictionary]) -> void:
	var n := runs.size()
	var champs := runs.filter(func(r: Dictionary) -> bool: return r.won).size()
	var reach := [0, 0, 0, 0, 0, 0]
	var round_in := [0.0, 0.0, 0.0, 0.0, 0.0]
	var round_out := [0.0, 0.0, 0.0, 0.0, 0.0]
	var round_wins := [0, 0, 0, 0, 0]
	var tier_g := {}
	var tier_w := {}
	var sum := {free_wins = 0.0, level = 0.0, deck = 0.0, books = 0.0, tips = 0.0, turns = 0.0, duels = 0.0}
	var by_week := {}
	for r: Dictionary in runs:
		for i in r.round_won.size():
			reach[i] += 1
			round_in[i] += r.round_conf_in[i]
			round_out[i] += r.round_conf_out[i]
			if r.round_won[i]:
				round_wins[i] += 1
		if r.won:
			reach[5] += 1
		for t in r.tier_games:
			tier_g[t] = int(tier_g.get(t, 0)) + r.tier_games[t]
			tier_w[t] = int(tier_w.get(t, 0)) + int(r.tier_wins.get(t, 0))
		sum.free_wins += r.free_wins
		sum.level += r.champ_level
		sum.deck += r.deck
		sum.books += r.books.size()
		sum.tips += r.tips_earned
		sum.turns += r.turns
		sum.duels += r.duels
		# Bruno win rate by how the week went (GDD §5.10: the week must matter).
		var bucket := "5-6 wins" if r.free_wins >= 5 else ("3-4 wins" if r.free_wins >= 3 else "0-2 wins")
		var b: Array = by_week.get(bucket, [0, 0])
		b[0] += 1
		b[1] += 1 if r.won else 0
		by_week[bucket] = b
	print("== bot %s · pick %s · shop %s" % [row.bot, row.pick, row.shop])
	print("   CHAMPION %d %%   free-day wins %.1f / %d   level at Championship %.1f   deck %.1f   books %.1f   Tips earned %.0f" % [
			roundi(100.0 * champs / n), sum.free_wins / n, runs[0].free_wins + runs[0].free_losses,
			sum.level / n, sum.deck / n, sum.books / n, sum.tips / n])
	var tiers := PackedStringArray()
	for t in ["easy", "even", "hard"]:
		if tier_g.has(t):
			tiers.append("%s %d %% (%d)" % [t, roundi(100.0 * tier_w.get(t, 0) / tier_g[t]), tier_g[t]])
	print("   free-day win rate by tier: %s" % "  ·  ".join(tiers))
	var names := ["R1 qualifier", "R2 qualifier", "R3 qualifier", "R4 Elodie", "R5 Bruno"]
	for i in 5:
		if reach[i] == 0:
			continue
		var wins_i: int = round_wins[i]
		print("   %-13s reached %3d %%  won %3d %% of those  Confidence in %4.0f  out (on a win) %4.0f" % [names[i],
				roundi(100.0 * reach[i] / n), roundi(100.0 * wins_i / reach[i]), round_in[i] / reach[i],
				round_out[i] / maxi(1, wins_i)])
	var weeks := PackedStringArray()
	for k in ["5-6 wins", "3-4 wins", "0-2 wins"]:
		if by_week.has(k):
			weeks.append("%s: %d %% of %d" % [k, roundi(100.0 * by_week[k][1] / by_week[k][0]), by_week[k][0]])
	print("   champion by free-day record: %s" % "  ·  ".join(weeks))
	print("   length: %.1f duels, %.0f player turns per run (%.1f per duel)\n" % [sum.duels / n, sum.turns / n,
			sum.turns / maxf(1.0, sum.duels)])


# ================================================================ tuning from the scene

## The properties a node in a .tscn overrides (Inspector values), without instancing the scene.
func _scene_props(path: String, node_name: String) -> Dictionary:
	var out := {}
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("run_sim: cannot load %s, using script defaults" % path)
		return out
	var st := scene.get_state()
	for i in st.get_node_count():
		if st.get_node_name(i) != node_name:
			continue
		for p in st.get_node_property_count(i):
			out[st.get_node_property_name(i, p)] = st.get_node_property_value(i, p)
	return out


func _apply_scene_props(node: Object, props: Dictionary) -> void:
	for key: String in props:
		if key != "script" and key in node:
			node.set(key, props[key])
