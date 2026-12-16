extends "res://tests/run_sim.gd"
## Gauntlet balance (GDD §5.11, GAUNTLET.md §5): bots play whole Gauntlet runs with the game's own
## rules and the tuning from scenes/main.tscn (GauntletDirector, SeasonDirector, Main). Reuses the
## run_sim bots, card picks and shopping. Measures, does not pass/fail; changes nothing.
##
## Run (headless):
##   godot --headless --path godot --script res://tests/gauntlet_sim.gd
##   … -- n=60 bot=smart shop=smart skip=none      one row
##   … -- g.big_hp=5.5 g.head_hp=6,7,4.5            any GauntletDirector Inspector value (arrays comma-separated)
##   … -- verbose=1                                 one line per run
##
## Skip policy (`skip=`): none = fights every table · ante2 = skips the Small table from Ante 2 on ·
## all = skips every table it may.

var gdir := GauntletDirector.new()


func _initialize() -> void:
	var n := 60
	var one := {}
	main_props = _scene_props("res://scenes/main.tscn", "Main")
	_apply_scene_props(director, _scene_props("res://scenes/main.tscn", "SeasonDirector"))
	_apply_scene_props(gdir, _scene_props("res://scenes/main.tscn", "GauntletDirector"))
	gdir.season_director = director
	gdir.persist = false
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0)
		var v := a.get_slice("=", 1)
		match k:
			"n": n = int(v)
			"bot", "shop", "skip": one[k] = v
			"kitchen": kitchen = v
			"verbose": verbose = v == "1"
			_:
				if k.begins_with("g.") and k.substr(2) in gdir:
					var cur = gdir.get(k.substr(2))
					if cur is PackedFloat32Array:
						gdir.set(k.substr(2), PackedFloat32Array(Array(v.split(",")).map(func(x: String) -> float: return float(x))))
					else:
						gdir.set(k.substr(2), int(v) if typeof(cur) == TYPE_INT else float(v))
				elif k.begins_with("d.") and k.substr(2) in director:
					var cur2 = director.get(k.substr(2))
					director.set(k.substr(2), int(v) if typeof(cur2) == TYPE_INT else float(v))
	var table: Array = []
	if not one.is_empty():
		table.append({bot = one.get("bot", "smart"), shop = one.get("shop", "smart"), skip = one.get("skip", "none")})
	else:
		table.append({bot = "smart", shop = "smart", skip = "none"})
		table.append({bot = "smart", shop = "smart", skip = "ante2"})
		table.append({bot = "mixed", shop = "smart", skip = "none"})
		table.append({bot = "simple", shop = "random", skip = "none"})
	print("gauntlet_sim: %d runs per row  ·  head_hp %s  head_pressure %s  small/big hp %.2f/%.2f  pressure %.2f/%.2f" % [
			n, gdir.head_hp, gdir.head_pressure, gdir.small_hp, gdir.big_hp, gdir.small_pressure, gdir.big_pressure])
	for row: Dictionary in table:
		var runs: Array[Dictionary] = []
		for i in n:
			runs.append(_play_gauntlet(row, 2000 + i))
		_report_gauntlet(row, runs)
	gdir.free()
	director.free()
	quit(0)


func _play_gauntlet(row: Dictionary, seed_: int) -> Dictionary:
	var run := RunState.start_kitchen(kitchen, int(main_props.get("player_confidence", Duel.PLAYER_CONFIDENCE)))
	run.reputation_threshold = int(main_props.get("reputation_threshold", RunState.REPUTATION_THRESHOLD))
	gdir.run_seed = seed_
	var g := gdir.start(run)
	var rng := SeededRng.stream(seed_, "gauntlet_sim")
	var res := {won = false, out = "", turns = 0, duels = 0, conf_left = [], level = 1, deck = 0}
	var guard := 0
	while g.status == "playing" and guard < 20:
		guard += 1
		while g.pending_level_ups > 0:
			g.take_level_up(_pick_mod(g.level_up_offer(), row, rng))
		if g.can_skip() and (row.skip == "all" or (row.skip == "ante2" and g.ante >= 2 and g.table == 0)):
			if g.skip() == "pantry":
				var offer := g.pantry_offer()
				var p := _pick_card(g, offer, row, rng)
				if p >= 0:
					g.run.add_card(offer[p].card)
			continue
		var f := g.current_table()
		var where := "A%d %s" % [g.ante, f.blind]
		g.begin_fight(f)
		var d := _duel(g, f, row, rng, seed_)
		res.turns += d.turn
		res.duels += 1
		var won := d.phase == "won"
		var settled := g.settle(d)
		if not won:
			res.out = where
			break
		res.conf_left.append(float(d.player.confidence) / g.run.max_confidence)
		for p in int(settled.card_picks):
			var offer := g.card_offer(d.enemy_def, settled.blind, p)
			var pick := _pick_card(g, offer, row, rng)
			if pick >= 0:
				g.run.add_card(offer[pick].card)
		if not settled.final:
			_shop(g, row, rng)
	res.won = g.status == "won"
	res.level = g.level
	res.deck = g.run.deck.size()
	if verbose:
		print("  run %d  %s  duels %d  L%d deck %d" % [seed_, "CHAMPION" if res.won else "out at " + res.out, res.duels, res.level, res.deck])
	return res


func _report_gauntlet(row: Dictionary, runs: Array[Dictionary]) -> void:
	var n := runs.size()
	var champs := 0
	var outs := {}
	var turns := 0.0
	var duels := 0.0
	var conf := 0.0
	var conf_n := 0
	for r: Dictionary in runs:
		if r.won:
			champs += 1
		else:
			outs[r.out] = int(outs.get(r.out, 0)) + 1
		turns += r.turns
		duels += r.duels
		for c: float in r.conf_left:
			conf += c
			conf_n += 1
	var spots := PackedStringArray()
	for a in range(1, 4):
		for b in Gauntlet.BLINDS:
			var k := "A%d %s" % [a, b]
			if outs.has(k):
				spots.append("%s %d" % [k, outs[k]])
	print("bot %-6s shop %-6s skip %-5s  champion %3d%%  ·  turns/table %.1f  ·  duels/run %.1f  ·  Confidence left after a win %d%%" % [
			row.bot, row.shop, row.skip, roundi(100.0 * champs / n), turns / maxf(1.0, duels), duels / n,
			roundi(100.0 * conf / maxf(1, conf_n))])
	print("    out at: " + (", ".join(spots) if not spots.is_empty() else "-"))
