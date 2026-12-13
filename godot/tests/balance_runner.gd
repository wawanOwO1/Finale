extends RefCounted
## Bots for balancing (GRAND_DESIGN §8, phase G), shared by tests/balance.gd and tests/sim.gd.
## "smart" = RivalAI playing Apis's side (close to a careful human), "simple" = plays random
## playable cards and serves any finished dish (a new player).
## Use: const Bots := preload("res://tests/balance_runner.gd"); Bots.run(enemy, "smart", 300, {})

static var _me: AiProfile


## Plays n duels; returns averaged stats.
static func run(enemy: EnemyDef, bot: String, n: int, opts: Dictionary) -> Dictionary:
	var wins := 0
	var turns := 0
	var in_range := 0
	var conf_left := 0
	var enemy_acts := 0
	var enemy_turns := 0
	var max_acts := 0
	var flow := [0, 0]
	var serves := {perfect = 0, all = 0, player = 0}
	var dealt := 0
	var taken := 0
	for s in range(1, n + 1):
		var o := opts.duplicate()
		o.seed = s
		# `deck` (card ids) and `books` pick the player's side; default = a fresh run (starter + Basics).
		var deck: Array[CardDef] = []
		for id: String in o.get("deck", []):
			deck.append(GameDB.card(id))
		if deck.is_empty():
			deck = GameDB.deck("starter")
		var books := PackedStringArray(o.get("books", ["basics"]))
		o.erase("deck")
		o.erase("books")
		var d := Duel.new(deck, enemy, GameDB.book_recipes(books), o)
		var acts := {n = 0}
		d.card_played.connect(func(side: String, _c: CardInstance) -> void:
			if side == "enemy":
				acts.n += 1)
		d.dish_revealed.connect(func(side: String, recipe: RecipeDef, perfect: bool, _sig: bool, _b: bool) -> void:
			if side == "enemy":
				acts.n += 1
			else:
				serves.player += 1
			if side != "enemy" and recipe:
				serves.all += 1
				if perfect:
					serves.perfect += 1)
		var rng := SeededRng.new(s * 7919)
		var safety := 0
		while not d.over() and safety < 60:
			safety += 1
			if bot == "hint":
				_hint_turn(d, rng)
			elif bot == "smart":
				_smart_turn(d)
			else:
				_simple_turn(d, rng)
			if d.over():
				break
			d.end_turn()
			var before: int = acts.n
			d.run_enemy_turn()
			enemy_turns += 1
			enemy_acts += acts.n - before
			max_acts = maxi(max_acts, acts.n - before)
		flow[0] += _mods(d.kitchen("player"))
		flow[1] += _mods(d.kitchen("enemy"))
		if d.phase == "won":
			wins += 1
			conf_left += d.player.confidence
		turns += d.turn
		dealt += d.enemy.max_confidence - d.enemy.confidence
		taken += d.player.max_confidence - d.player.confidence
		if d.turn >= 5 and d.turn <= 8:
			in_range += 1
	return {
		win_pct = roundi(100.0 * wins / n),
		turns = float(turns) / n,
		in_range_pct = roundi(100.0 * in_range / n),
		conf_left = float(conf_left) / maxi(1, wins),
		acts_per_turn = float(enemy_acts) / maxi(1, enemy_turns),
		max_acts = max_acts,
		flow_player = float(flow[0]) / n,
		flow_enemy = float(flow[1]) / n,
		perfect_pct = roundi(100.0 * serves.perfect / maxi(1, serves.all)),
		serves = float(serves.player) / n,
		## Damage per player turn: dealt to the rival, taken from it.
		dealt_per_turn = float(dealt) / maxi(1, turns),
		taken_per_turn = float(taken) / maxi(1, turns),
	}


static func _mods(k: Kitchen) -> int:
	var total := 0
	for v in k.modifiers.values():
		total += v
	return total


static func _smart_turn(d: Duel) -> void:
	if _me == null:
		_me = AiProfile.new()
		_me.w_attack = 1.0
		_me.w_defend = 0.6
		_me.w_patience = 0.3
		_me.w_debuff = 0.6
	for _i in RivalAI.MAX_STEPS:
		var a := RivalAI.choose(d, "player", _me)
		match a.kind:
			"place":
				d.play(a.uid, a.station)
			"technique":
				d.play(a.uid)
			"serve":
				d.serve(a.station)
				var offer := d.kitchen("player").offer
				if not offer.is_empty():
					d.pick_modifier(RivalAI.pick_modifier(d, offer, "player", _me).id)
		if a.kind == "end" or d.over():
			return


static func _simple_turn(d: Duel, rng: SeededRng) -> void:
	for _k in 10:
		var playable: Array[CardInstance] = []
		for c in d.hand:
			if d.can_play(c.uid).ok:
				playable.append(c)
		if playable.is_empty():
			break
		d.play(playable[rng.index(playable.size())].uid)
	for st in d.station_count():
		var want: bool = d.stack(st).size() >= 5 or d.on_fire() if d.combo() \
				else not d.recipe_check(st).ready.is_empty() or d.stack(st).size() >= 4
		if d.can_serve(st).ok and want:
			d.serve(st)
			var offer := d.kitchen("player").offer
			if not offer.is_empty():
				d.pick_modifier(offer[rng.index(offer.size())].id)
			break


## "hint" = a new player who follows the recipe hints (Duel.combo_plan, the numbers on the hand
## cards): plays the numbered cards in order and Serves as soon as the Counter holds a dish. With
## no hint it plays random ingredients like the simple bot. Attack Techniques go last.
static func _hint_turn(d: Duel, rng: SeededRng) -> void:
	if not d.combo():
		_simple_turn(d, rng)
		return
	var plan := d.combo_plan()
	for uid: int in plan.uids:
		if d.can_play(uid).ok:
			d.play(uid)
	if plan.uids.is_empty():
		for _k in 3:
			var pick: Array[CardInstance] = []
			for c in d.hand:
				if c.def.is_ingredient() and d.can_play(c.uid).ok and c.def.cost < d.player.heat:
					pick.append(c)
			if pick.is_empty() or d.stack(0).size() >= 5:
				break
			d.play(pick[rng.index(pick.size())].uid)
	var sc := d.combo_score()
	if d.can_serve(0).ok and (not sc.dishes.is_empty() or d.stack(0).size() >= 5 or d.on_fire()):
		d.serve(0)
		var offer := d.kitchen("player").offer
		if not offer.is_empty():
			d.pick_modifier(offer[0].id)
	for _k in 4:
		var played := false
		for c in d.hand:
			if not c.def.is_ingredient() and d.can_play(c.uid).ok:
				d.play(c.uid)
				played = true
				break
		if not played:
			break
