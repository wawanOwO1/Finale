extends SceneTree
## Headless checks for the Gauntlet (GDD §5.11, GAUNTLET.md): tables per Ante, Tags, Boss Rules,
## rewards, level-ups, a loss ends the run, the Champion after Ante 3, and the records file.
## Run:  godot --headless --path godot --script res://tests/gauntlet_check.gd

var failures := 0


func _initialize() -> void:
	_tables()
	_skips()
	_rules()
	_rewards()
	_end_of_run()
	_records()
	print("gauntlet_check: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)


func _check(label: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + label)


## A Gauntlet tuned like the game (the director with its default values).
func _new(seed_ := 7) -> Gauntlet:
	var sd := SeasonDirector.new()
	var gd := GauntletDirector.new()
	gd.season_director = sd
	gd.persist = false
	gd.run_seed = seed_
	var g := gd.start(RunState.start())
	sd.free()
	gd.free()
	return g


## Play the current table to a result without a real duel.
func _play(g: Gauntlet, won: bool) -> Dictionary:
	var f := g.current_table()
	g.begin_fight(f)
	return g._settle(won)


func _tables() -> void:
	print("tables")
	var g := _new()
	var t := g.ante_tables()
	_check("Ante 1 is Tony, a grunt, then Rosa", t[0].enemy == "tony" and t[0].kind == "tutorial" and t[1].has("grunt") and t[2].enemy == "rosa")
	_check("Tony cannot be skipped", not g.can_skip())
	_check("the Head Chef has a Boss Rule, the others a Tag", Gauntlet.RULES.has(t[2].rule) and Gauntlet.TAGS.has(t[1].tag))
	_check("the posters stay the same when asked again", g.ante_tables()[1].grunt.first == t[1].grunt.first)
	var t2 := g.ante_tables(2)
	_check("Ante 2: grunts at level 3 and 4, then Élodie", t2[0].level == 3 and t2[1].level == 4 and t2[2].enemy == "elodie")
	_check("Ante 3 ends with Bruno", g.ante_tables(3)[2].enemy == "bruno")
	var rules := PackedStringArray([g.ante_rule(1), g.ante_rule(2), g.ante_rule(3)])
	_check("three different Boss Rules", rules[0] != rules[1] and rules[1] != rules[2] and rules[0] != rules[2])
	g.run.confidence = 10
	g.begin_fight(g.current_table())
	_check("Confidence is full at every table", g.run.confidence == g.run.max_confidence)
	var r := g.rival(t[2])
	var rosa := GameDB.enemy("rosa")
	_check("the Head Chef uses head_hp", r.enemy.confidence == roundi(rosa.confidence * g.head_hp[0]))
	var small := g.rival(t[1])
	_check("a Big table grunt is scaled up", small.enemy.confidence > g.enemy_def(t[1]).confidence)
	_check("a loss ends the run (result screen)", g.loss_ends_run())


func _skips() -> void:
	print("skips")
	for tag in Gauntlet.TAGS:
		var g := _new()
		_play(g, true)
		# Force the Big table's Tag to the one under test.
		var tips := g.run.tips
		var max_conf := g.run.max_confidence
		var day := g.day
		g.met.clear()
		var got := _skip_with(g, tag)
		_check("%s: skip moves to the Head Chef" % tag, got == tag and g.table == 2 and g.day == day + 1 and g.skipped == 1)
		match tag:
			"cash":
				_check("Windfall pays its Tips", g.run.tips == tips + g.tag_tips)
			"tough":
				_check("Thick Apron raises max Confidence", g.run.max_confidence == max_conf + g.tag_confidence)
			"double":
				var res := _play(g, true)
				_check("Big Tipper doubles the next win", res.doubled and res.tips == g.table_tips.boss * 2 and not g.tags.has("double"))
			"trim":
				_check("Clean Slate makes the next removal free", g.removal_cost() == 0)
				var deck := g.run.deck.size()
				_check("the free removal works and uses the Tag", g.remove_card(g.run.deck[0]) and g.run.deck.size() == deck - 1
						and not g.tags.has("trim") and g.removal_cost() == g.removal_price)
			"pantry":
				var offer := g.pantry_offer()
				_check("Secret Pantry offers 3 cards, one Uncommon or better", offer.size() == 3 and offer[0].card.rarity >= 1)
	var h := _new()
	_play(h, true)
	_play(h, true)
	_check("the Head Chef cannot be skipped", not h.can_skip() and h.skip() == "")


## Skip the current table as if its Tag were `tag`.
func _skip_with(g: Gauntlet, tag: String) -> String:
	var f := g.current_table()
	# skip() reads the Tag off the table; replace the rolled one for the test.
	var real: String = f.tag
	if real == tag:
		return g.skip()
	var got := g.skip()
	# Undo the rolled Tag's effect and apply the one under test.
	match real:
		"cash":
			g.run.tips -= g.tag_tips
			g.tips_earned -= g.tag_tips
		"tough":
			g.run.change_max_confidence(-g.tag_confidence)
		"double", "trim":
			g.tags.remove_at(g.tags.find(real))
	match tag:
		"cash":
			g.run.add_tips(g.tag_tips)
		"tough":
			g.run.change_max_confidence(g.tag_confidence)
		"double", "trim":
			g.tags.append(tag)
	return tag if got != "" else ""


func _rules() -> void:
	print("Boss Rules")
	var g := _new()
	var base := {overcook_cap = 12, player_hand_size = 5, hold_overcook = 2, burn_penalty = 5, intent_chance = 0.25,
			intent_greedy_chance = 0.6, knock_cards = 2, splash_overcook = 3}
	var want := {small_burner = ["overcook_cap", 8], short_staffed = ["player_hand_size", 4], hot_kitchen = ["hold_overcook", 3],
			strict = ["burn_penalty", 10], heavy_hands = ["knock_cards", 3]}
	for rule in Gauntlet.RULES:
		var opts := base.duplicate()
		g.current = {kind = "gauntlet", blind = "boss", rule = rule}
		g.adjust_opts(opts)
		if want.has(rule):
			_check("%s changes %s" % [rule, want[rule][0]], opts[want[rule][0]] == want[rule][1])
		else:
			_check("%s raises the intent chance" % rule, opts.intent_chance > 0.25)
	var opts2 := base.duplicate()
	g.current = {kind = "gauntlet", blind = "big"}
	g.adjust_opts(opts2)
	_check("no rule outside the Head Chef", opts2 == base)
	var s := Season.start(RunState.start(), 3)
	var opts3 := base.duplicate()
	s.adjust_opts(opts3)
	_check("the Season leaves the opts alone", opts3 == base)


func _rewards() -> void:
	print("rewards")
	var g := _new()
	var res := _play(g, true)
	_check("Small table: Small Tips, no card", res.tips == g.table_tips.small and res.card_picks == 0 and g.table == 1)
	res = _play(g, true)
	_check("Big table: a card pick", res.card_picks == 1 and res.xp == 0)
	var max_conf := g.run.max_confidence
	res = _play(g, true)
	_check("Head Chef: level up, +max Confidence", res.level_ups == 1 and g.level == 2 and g.pending_level_ups == 1
			and g.run.max_confidence == max_conf + g.level_confidence)
	_check("then Ante 2 starts", g.ante == 2 and g.table == 0 and g.table_states.is_empty() and g.day == 4)
	var offer := g.card_offer(GameDB.enemy("rosa"), "boss", 0)
	_check("the Head Chef's pick holds an Uncommon or better", offer.any(func(o: Dictionary) -> bool: return o.card.rarity >= 1))
	_check("no Rival Notes", g.notes_for_sale().is_empty())
	_check("Uncommon cards are in the Market at level 1", _new().rarity_unlocked(1))
	_check("the Market restocks per table", g.market_stock().size() > 0)


func _end_of_run() -> void:
	print("end of run")
	var g := _new()
	_play(g, true)
	var res := _play(g, false)
	_check("a loss ends the run", g.status == "over" and not res.won and g.ante == 1 and g.blind() == "big")
	var w := _new()
	for i in 9:
		res = _play(w, true)
		w.pending_level_ups = 0
	_check("Champion after Bruno", w.status == "won" and res.final and w.tables_cleared() == 9 and w.level == 4)
	_check("no fight after the end", w.forced_fight().is_empty())


func _records() -> void:
	print("records")
	var gd := GauntletDirector.new()
	gd.records_path = "user://gauntlet_check.save"
	if FileAccess.file_exists(gd.records_path):
		DirAccess.remove_absolute(gd.records_path)
	_check("no records yet", gd.records().runs == 0 and GauntletDirector.best_text(gd.records()) != "")
	var g := _new()
	_play(g, true)
	_play(g, false)
	var r := gd.record(g)
	_check("a run is recorded with its best table", r.new_best and gd.records().runs == 1 and gd.records().best_table == 1)
	_check("the title line names the best table", GauntletDirector.best_text(gd.records()).contains("Big table"))
	var w := _new()
	for i in 9:
		_play(w, true)
	gd.record(w)
	_check("a Champion is counted", gd.records().champions == 1 and gd.records().runs == 2 and gd.records().best_table == 9)
	DirAccess.remove_absolute(gd.records_path)
	gd.free()
