extends SceneTree
## Headless checks for the calendar run (GDD §5): calendar, Arena offers, rival scaling, rewards and
## the loss penalty, levels and run modifiers, the Championship, shops, and save/Continue.
## Run:  godot --headless --path godot --script res://tests/season_check.gd

var failures := 0


func _initialize() -> void:
	_calendar()
	_arena_and_rivals()
	_grunts()
	_levels()
	_championship()
	_shops()
	_save()
	_tutorial_hints()
	_kitchens()
	print("season_check: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)


func _check(label: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + label)


func _new(seed_ := 11) -> Season:
	return Season.start(RunState.start(), seed_)


## Play the current fight to a result without a real duel.
func _play(s: Season, won: bool, fight := {}) -> Dictionary:
	if fight.is_empty():
		fight = s.forced_fight()
		if fight.is_empty():
			fight = s.arena_offers()[1]
	s.begin_fight(fight)
	return s._settle(won)


func _calendar() -> void:
	print("calendar")
	var s := _new()
	_check("Day 1 is the tutorial vs Tony", s.phase() == "tutorial" and s.forced_fight().enemy == "tony")
	var r := _play(s, true)
	_check("Tony pays the starter purse", r.tips == 100 and s.run.tips == 100)
	_check("Day 2 is a free day with no forced fight", s.day == 2 and s.phase() == "free" and s.forced_fight().is_empty())
	_check("Championship is on Day 8", s.championship_day() == 8 and s.days_to_championship() == 6)
	r = _play(s, false)
	_check("a free-day loss costs 30% of your Tips", r.lost_tips == 30 and s.run.tips == 70)
	_check("a free-day loss does not end the run", s.status == "playing" and not s.run.over and s.day == 3)
	# Arena tiers (GDD §5.3): Easy pays no card, Even one pick, Hard two; a Hard loss costs less.
	var offers := s.arena_offers()
	var picks := []
	for i in 3:
		var t := _new(21)
		t.day = 3
		t.run.tips = 100
		t.begin_fight(t.arena_offers()[i])
		picks.append(t._settle(true).card_picks)
	_check("card picks per tier: Easy 0, Even 1, Hard 2", picks == [0, 1, 2])
	var h := _new(22)
	h.day = 3
	h.run.tips = 100
	h.begin_fight(h.arena_offers()[2])
	_check("a Hard loss costs 15% of your Tips", h._settle(false).lost_tips == 15 and offers[2].tier == "hard")
	var first := s.card_offer(GameDB.enemy("rosa"), "hard", 0)
	var second := s.card_offer(GameDB.enemy("rosa"), "hard", 1)
	_check("the second Hard pick is a different draw", first.map(func(o: Dictionary) -> String: return o.card.id)
			!= second.map(func(o: Dictionary) -> String: return o.card.id))
	s.run.confidence = 10
	s.begin_fight(s.arena_offers()[0])
	_check("free-day duels start at full Confidence", s.run.confidence == s.run.max_confidence)
	s._settle(true)
	while s.phase() != "championship":
		_play(s, true)
	_check("after the free days comes the Championship, round 1", s.day == 8 and s.champ_round == 1)


func _arena_and_rivals() -> void:
	print("arena + rivals")
	var s := _new()
	_play(s, true)
	s.level = 3
	var offers := s.arena_offers()
	_check("3 offers: easy, even, hard", offers.map(func(o: Dictionary) -> String: return o.tier) == ["easy", "even", "hard"])
	_check("levels are L-1, L, L+1..2", offers[0].level == 2 and offers[1].level == 3 and offers[2].level in [4, 5])
	var ids := {}
	for o in offers:
		ids[o.enemy] = true
	_check("three different rivals", ids.size() == 3)
	_check("same day + seed = same offers", s.arena_offers() == offers)
	var base := GameDB.enemy("rosa")
	var r := s.rival({kind = "arena", tier = "hard", enemy = "rosa", level = 4})
	_check("level 4 rival has more Confidence", r.enemy.confidence == roundi(base.confidence * (1.0 + 3 * s.rival_confidence_per_level)))
	_check("level 4 rival has 3 extra cards", r.deck.size() == base.deck.cards.size() + 3)
	_check("level 3+ regular starts with a Flow modifier", r.modifiers.size() == 1)
	_check("the base EnemyDef is not changed", GameDB.enemy("rosa").confidence == base.confidence)
	var d := Duel.new(s.run.duel_deck(), r.enemy, s.run.recipes(), s.run.duel_opts(s.duel_opts(r)))
	_check("the duel uses the scaled rival", d.enemy.confidence == r.enemy.confidence)


func _grunts() -> void:
	print("grunts")
	var s := _new(31)
	_play(s, true)
	var offers := s.arena_offers()
	_check("Arena rivals are rolled grunts", offers.all(func(o: Dictionary) -> bool: return GruntGen.is_grunt(o.enemy)))
	var names := {}
	for o in offers:
		names[o.grunt.first] = true
	_check("three different names", names.size() == 3)
	var g: Dictionary = offers[1].grunt
	var e := s.enemy_def(offers[1])
	_check("the grunt fights in their style and cuisine", e.specialty == g.cuisine and e.weakness == g.weakness
			and e.weakness != e.specialty and e.deck == GameDB.enemy(g.base).deck and e.name == g.name)
	_check("their kitchen is their cuisine's", e.kitchen_pool.map(func(c: CardDef) -> String: return c.id) == GruntGen.KITCHENS[g.cuisine])
	var r := s.rival(offers[1])
	_check("the grunt duels", Duel.new(s.run.duel_deck(), r.enemy, s.run.recipes(), s.run.duel_opts(s.duel_opts(r))).enemy_def.id == g.id)
	_check("a grunt has a 2D look", not s.look(offers[1]).is_empty() and s.look({enemy = "bruno"}).body == "huge")
	var lv7 := GruntGen.roll(77, 7)
	_check("a Lv 7 grunt has a nickname and more gear", lv7.name.begins_with("\"") and GruntGen.look(lv7, 7).extras.size() >= 4)
	s.begin_fight(offers[0])
	var fought: String = offers[0].grunt.first
	s._settle(true)
	var seen_again := false
	for d in 4:
		for o in s.arena_offers():
			if o.grunt.first == fought:
				seen_again = true
		_play(s, true)
	_check("a name you fought does not come back", not seen_again)
	var t := _new(5)
	_play(t, true)
	t.day = 6
	_check("rivals level with the calendar even at Lv 1", t.level == 1 and t.rival_level() == 3 and t.arena_offers()[1].level == 3)
	var data := t.to_dict()
	var back := Season.new()
	Season.restore(back, data)
	_check("grunt offers survive a reload", back.arena_offers() == t.arena_offers() and back.met == t.met)


func _levels() -> void:
	print("levels")
	var s := _new()
	s.add_xp(49)
	_check("49 XP is still level 1", s.level == 1)
	s.add_xp(1)
	_check("50 XP = level 2, +10 max Confidence", s.level == 2 and s.run.max_confidence == 110 and s.pending_level_ups == 1)
	var offer := s.level_up_offer()
	_check("level-up offers 3 modifiers", offer.size() == 3)
	# Same rules as a Chef's Flow offer: no Free Move (nothing to move on the Counter), no Spice
	# Whisperer for a deck without SPICE (the starter has none).
	var dead := false
	for lvl in range(2, 30):
		var probe := _new(lvl)
		probe.level = lvl
		probe.pending_level_ups = 1
		for m in probe.level_up_offer():
			dead = dead or m.id == "free_move" or m.id == "spice_whisperer"
	_check("level-up never offers Free Move or an off-build modifier", not dead)
	var spicy := _new(3)
	for _i in 3:
		spicy.run.add_card(GameDB.card("chili"))
	_check("a SPICE deck can be offered Spice Whisperer", spicy.deck_build_tags().has("SPICE"))
	s.take_level_up(offer[0].id)
	_check("the pick becomes a run modifier", s.run_mods.get(offer[0].id, 0) == 1 and s.pending_level_ups == 0)
	s.add_xp(75)
	_check("level 3 draws +1 card", s.level == 3 and s.hand_size() == Duel.HAND_SIZE + 1)
	s.level = 5
	_check("level 5 gets +1 Heat", s.max_heat() == Duel.MAX_HEAT + 1)
	var r := s.rival({kind = "arena", tier = "even", enemy = "tony", level = 1})
	var d := Duel.new(s.run.duel_deck(), r.enemy, s.run.recipes(), s.run.duel_opts(s.duel_opts(r)))
	_check("duel starts with the run modifier", d.kitchen("player").mod(offer[0].id) == 1)
	_check("duel uses the level hand size and Heat", d.kitchen("player").hand_size == 6 and d.player.heat >= 4)
	# Second Wind heals after a win; on free days Confidence is full anyway, so Flow leaves it out.
	s.current = {kind = "arena", tier = "even"}
	_check("free-day duels never offer Second Wind", s.duel_opts(r).player_no_offer.has("second_wind"))
	s.current = {kind = "championship", tier = "even"}
	_check("Championship duels can offer it", s.duel_opts(r).player_no_offer.is_empty())
	s.current = {}
	# A Hard win: one reward card is Uncommon or rarer.
	var rare_ok := true
	for day in range(2, 40):
		s.day = day
		var picks := s.card_offer(GameDB.enemy("rosa"), "hard")
		rare_ok = rare_ok and picks.any(func(o: Dictionary) -> bool: return o.card.rarity >= s.hard_reward_rarity)
	_check("a Hard reward always has an Uncommon+ card", rare_ok)


func _championship() -> void:
	print("championship")
	var s := _new()
	_play(s, true)
	while s.phase() != "championship":
		_play(s, true)
	var rounds := s.championship_rounds()
	_check("5 rounds: 3 grunts, Élodie, Bruno", rounds.size() == 5 and GruntGen.is_grunt(rounds[0].enemy)
			and rounds[3].enemy == "elodie" and rounds[4].enemy == "bruno")
	_check("qualifier levels climb", rounds[1].level == rounds[0].level + 1 and rounds[2].level == rounds[0].level + 2)
	# Qualifier tuning (GDD §5.4): own HP / hit multipliers and a flat level when the step is 0.
	var q := _new()
	q.tier_hp = {easy = 1.0, even = 5.0, hard = 6.0}
	q.tier_pressure = {easy = 1.0, even = 1.3, hard = 1.7}
	var even_q := q.rival(rounds[0])
	q.qualifier_hp = 4.0
	q.qualifier_pressure = 0.9
	var own_q := q.rival(rounds[0])
	_check("qualifiers use their own HP and hits, not Even's", own_q.enemy.confidence < even_q.enemy.confidence
			and own_q.enemy.pressure_scale < even_q.enemy.pressure_scale)
	_check("an Arena Even fight still uses Even", q.rival(q.arena_offers()[1]).enemy.pressure_scale
			== q.enemy_def(q.arena_offers()[1]).pressure_scale * 1.3)
	s.qualifier_level_step = 0
	var flat := s.championship_rounds()
	_check("level step 0: all three qualifiers at the Championship level", flat[0].level == flat[1].level and flat[1].level == flat[2].level)
	s.qualifier_level_step = 1
	s.run.confidence = 50
	s.begin_fight(s.forced_fight())
	_check("Championship keeps your Confidence", s.run.confidence == 50)
	var r := s._settle(true)
	_check("a won round heals 30% and moves on", r.healed == roundi(s.run.max_confidence * 0.3) and s.champ_round == 2)
	_play(s, true)
	_play(s, true)
	_play(s, true)
	_check("round 5 is Bruno", s.forced_fight().enemy == "bruno")
	_play(s, true)
	_check("beating Bruno wins the run", s.status == "won")
	var t := _new()
	_play(t, true)
	while t.phase() != "championship":
		_play(t, true)
	_play(t, false)
	_check("a Championship loss ends the run", t.status == "over" and t.forced_fight().is_empty())


func _shops() -> void:
	print("shops")
	var s := _new()
	_play(s, true)
	s.run.tips = 1000
	var stock := s.market_stock()
	_check("Market shows 5 cards", stock.size() == 5)
	_check("level 1 Market sells only Commons", stock.all(func(o: Dictionary) -> bool: return o.card.rarity == CardDef.Rarity.COMMON))
	var deck_before := s.run.deck.size()
	_check("buying a card adds it and costs its price", s.buy_card(0) and s.run.deck.size() == deck_before + 1
			and s.run.tips == 1000 - stock[0].price)
	_check("a sold slot cannot be bought twice", not s.buy_card(0) and s.market_stock()[0].sold)
	s.level = 3
	_check("level 3 unlocks Rare cards", s.rarity_unlocked(CardDef.Rarity.RARE))
	var books := s.books_for_sale()
	_check("Bookshop has the 3 books you do not own, one on sale", books.size() == 3
			and books.filter(func(o: Dictionary) -> bool: return o.sale).size() == 1)
	_check("buying a book masters it", s.buy_book(books[0].book.id) and s.run.has_book(books[0].book.id))
	_check("Rival Notes are not sold before Day 3", s.notes_for_sale().is_empty())
	_play(s, true)
	_check("Rival Notes from Day 3", s.notes_for_sale().has("bruno") and s.buy_notes("bruno") and s.scouted.has("bruno"))
	var tips := s.run.tips
	_check("card removal costs 50 and works once a day", s.remove_card(s.run.deck[0]) and s.run.tips == tips - 50
			and not s.can_remove_today())
	_play(s, true)
	_check("the next removal costs 75", s.removal_cost() == 75 and s.can_remove_today())
	var poor := _new()
	_check("no Tips, no purchase", not poor.buy_card(0) and not poor.buy_tool("family_recipe"))


func _save() -> void:
	print("save")
	var s := _new(23)
	_play(s, true)
	_play(s, false)
	s.add_xp(60)
	s.take_level_up(s.level_up_offer()[0].id)
	s.run.tips = 400
	s.buy_card(1)
	s.begin_fight(s.arena_offers()[2])
	var data := s.to_dict()
	var path := OS.get_user_data_dir().path_join("season_check.save")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_var(data)
	f = null
	var back := Season.new()
	_check("a saved run restores", Season.restore(back, FileAccess.open(path, FileAccess.READ).get_var()))
	DirAccess.remove_absolute(path)
	_check("day, level, Tips, deck and modifiers survive", back.day == s.day and back.level == s.level
			and back.run.tips == s.run.tips and back.run.deck.size() == s.run.deck.size() and back.run_mods == s.run_mods)
	_check("today's offers are the same after loading", back.arena_offers() == s.arena_offers()
			and back.market_stock()[1].sold)
	var tips := back.run.tips
	var r := back.forfeit()
	_check("a duel left running counts as a loss", r.won == false and back.run.tips == tips - floori(tips * back.hard_loss_tips_fraction)
			and not back.duel_in_progress)
	_check("an old save version is refused", not Season.restore(Season.new(), {version = 0}))


## The Day 1 opening hand and the recipe hints (GDD §4.1, §4.5).
func _tutorial_hints() -> void:
	var s := _new()
	var fight := s.forced_fight()
	s.begin_fight(fight)
	var r := s.rival(fight)
	var opts := s.run.duel_opts(s.duel_opts(r))
	opts.combo = true
	var d := Duel.new(s.run.duel_deck(), r.enemy, s.run.recipes(), opts)
	var ids := d.hand.map(func(c: CardInstance) -> String: return c.def.id)
	_check("the tutorial hand opens with Bread and Butter", ids.has("bread") and ids.has("butter"))
	var plan := d.combo_plan()
	_check("the recipe hint finds a dish in the opening hand", plan.uids.size() >= 2 and plan.dishes >= 1 and plan.hit > plan.now_hit)
	for uid: int in plan.uids:
		d.play(uid)
	_check("playing the hint order cooks that many dishes", d.combo_score().dishes.size() == plan.dishes)
	var b := RecipeMatch.building(d.recipes, [_card("butter"), _card("egg")])
	_check("Butter, Egg is Omelette 2/3, next a Veggie", b.recipe != null and b.recipe.id == "omelette" and b.done == 2 and b.next == "VEGGIE")
	s.current = {kind = "arena", tier = "even"}
	_check("Arena duels have no fixed opening", (s.duel_opts(r).player_opening as PackedStringArray).is_empty())


## Starting kitchens (GDD §5.12): every kitchen is playable from the first hand.
func _kitchens() -> void:
	print("starting kitchens")
	var list := GameDB.starter_kitchens()
	_check("three kitchens, the Diner first", list.size() == 3 and list[0].id == RunState.START_KITCHEN)
	for k in list:
		var run := RunState.start_kitchen(k.id)
		_check("%s: 10 cards, its books" % k.name, run.deck.size() == 10 and run.books == k.books)
		var cards: Array[CardInstance] = []
		for c in run.deck:
			cards.append(CardInstance.new(cards.size(), c))
		var cooks := run.recipes().filter(func(r: RecipeDef) -> bool:
			return RecipeMatch.progress(r, [] as Array[CardInstance], cards, 99).missing == 0).map(func(r: RecipeDef) -> String: return r.id)
		var shown := Array(k.dishes)
		cooks.sort()
		shown.sort()
		_check("%s: the pick screen lists exactly the dishes it can cook %s" % [k.name, cooks], cooks == shown)
		_check("%s: saved with the run" % k.name, RunState.from_dict(run.to_dict()).kitchen == k.id)
		var s := Season.start(run, 11)
		var fight := s.forced_fight()
		s.begin_fight(fight)
		var opts := run.duel_opts(s.duel_opts(s.rival(fight)))
		opts.combo = true
		var d := Duel.new(run.duel_deck(), s.rival(fight).enemy, run.recipes(), opts)
		_check("%s: the first hand already cooks a dish" % k.name, d.combo_plan().dishes >= 1)
	var diner := Rewards.general_pool(RunState.start_kitchen("diner"))
	var grill := Rewards.general_pool(RunState.start_kitchen("grill"))
	_check("a kitchen is only offered the basics it lacks", not diner.has(GameDB.card("egg")) and grill.has(GameDB.card("egg"))
			and not grill.has(GameDB.card("bread")))


func _card(id: String) -> CardInstance:
	return CardInstance.new(900 + id.length(), GameDB.card(id))
