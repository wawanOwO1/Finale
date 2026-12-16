class_name Season
extends RefCounted
## The calendar run (GDD §5): Day 1 tutorial vs Tony, free days with one Arena duel each and the
## hub in between, then a forced Championship that ends with the boss. Levels, XP, the Market,
## the Bookshop and the Practice Kitchen live here too. Pure rules, no nodes: the SeasonDirector
## node holds one (with the Inspector tuning copied in), Main shows it and plays the duels.
##
## Every random pick (Arena offers, Market stock, level-up offers, Championship draw) comes from
## a stream named after the day or level, derived from one run seed, so a saved run reloads to
## exactly the same offers without storing RNG state.

## 2: meal-kind cuisines and the Baker's Notebook (15 Dec); older runs are dropped.
const SAVE_VERSION := 2
const TIERS: PackedStringArray = ["easy", "even", "hard"]

# ---------------------------------------------------------------- tuning (SeasonDirector copies its Inspector values in)
var free_days := 6
var tutorial_enemy := "tony"
## Card ids Apis draws first in the tutorial duel (Duel opts player_opening).
var tutorial_opening := PackedStringArray(["bread", "butter"])
var tutorial_tips := 100
var tutorial_xp := 35
var win_tips := {easy = 40, even = 70, hard = 140}
var win_xp := {easy = 20, even = 35, hard = 55}
## Share of your Tips lost on a free-day loss (rounded down).
var loss_tips_fraction := 0.3
## Share of your Tips lost on a Hard loss (a bold try may be cheaper to fail than a sloppy Even).
var hard_loss_tips_fraction := 0.15
## Card rewards (pick 1 of 3, or skip) after an Arena win, per tier.
var card_picks := {easy = 0, even = 1, hard = 2}
var loss_xp := 5
## After a Hard win one card of the reward is at least this CardDef.Rarity (1 = Uncommon).
var hard_reward_rarity := 1
## Level 2 needs xp_first XP, each later level xp_step more than the one before.
var xp_first := 50
var xp_step := 25
var level_confidence := 10
var draw_level := 3
var heat_level := 5
## Regular rivals: Confidence × (1 + this × (level − 1)), +1 kitchen card per level above 1.
var rival_confidence_per_level := 0.15
## Rival HP v2 (GDD §4.1): base Confidence × this per tier, before the level scaling. The Combo
## Stack hits far harder than the old stations. 1 = the old numbers (SeasonDirector sets 3.5/4.5/6, elite 9, boss 4.5).
var tier_hp := {easy = 1.0, even = 1.0, hard = 1.0}
## The boss already has a much bigger base Confidence, so it gets its own multiplier instead of its tier's.
var boss_hp := 1.0
## Same for the Championship elite (round 4).
var elite_hp := 1.0
## How hard rivals hit per tier: × the rival's own pressure_scale (Duel.rival_scale: Pressure,
## Spicy and Composure). The boss and the elite use their own value instead of their tier's.
var tier_pressure := {easy = 1.0, even = 1.0, hard = 1.0}
var boss_pressure := 1.0
var elite_pressure := 1.0
## Rival hits × (1 + this × (level − 1)), so later fights keep up with the player's growing deck.
var rival_pressure_per_level := 0.0
## Regulars at this level or higher start the duel with one random Flow modifier.
var rival_modifier_level := 3
var championship_heal := 0.3
## Championship qualifiers (rounds 1-3): their own HP and hit multipliers (instead of the Even tier's), and how
## many levels each round adds over the first (GDD §5.4). Negative = use the Even values.
var qualifier_hp := -1.0
var qualifier_pressure := -1.0
var qualifier_level_step := 1
## Rival levels never fall behind the calendar: from Day 2 the floor is +1 every this many days (GDD §5.3).
var day_level_every := 2
var elite := "elodie"
var boss := "bruno"
## Price ranges per CardDef.Rarity, and the level each rarity unlocks at.
var card_prices: Array[Vector2i] = [Vector2i(45, 60), Vector2i(80, 100), Vector2i(140, 170), Vector2i(220, 260)]
var rarity_levels: PackedInt32Array = [1, 2, 3, 4]
var market_cards := 5
var tool_price := 150
var book_prices := Vector2i(150, 220)
var book_sale := 0.25
var notes_price := 60
var notes_from_day := 3
var removal_price := 50
var removal_step := 25

# ---------------------------------------------------------------- state
var run: RunState
var run_seed := 0
var day := 1
var level := 1
var xp := 0
## Run modifiers picked on level-up (GDD §5.5): id -> stacks, active from turn 1 of every duel.
var run_mods := {}
var pending_level_ups := 0
var wins := 0
var losses := 0
## Championship: 0 = not started, 1..5 = the round being played; the level it started at.
var champ_round := 0
var championship_level := 1
## "playing" | "won" | "over"
var status := "playing"
## The fight being played: {kind: "tutorial" | "arena" | "championship", tier, enemy, level}.
var current := {}
## Set while a duel is running; a reload with it set counts that duel as lost (GDD §5.9).
var duel_in_progress := false
## Market slots bought today, rival notes bought, removals this run, the day of the last removal.
var bought_today := PackedInt32Array()
var scouted := PackedStringArray()
var removals := 0
var removed_on_day := 0
var tips_earned := 0
## Grunt first names already fought → the day (a name does not come back on a later day).
var met := {}


static func start(run_: RunState, seed_: int) -> Season:
	var s := Season.new()
	s.run = run_
	s.run_seed = seed_
	run_.pay_rival_tips = false
	run_.loss_ends_run = false
	return s


# ================================================================ calendar

func championship_day() -> int:
	return free_days + 2


## "tutorial" | "free" | "championship" (status says whether the run already ended).
func phase() -> String:
	if day <= 1:
		return "tutorial"
	return "championship" if day >= championship_day() else "free"


func days_to_championship() -> int:
	return maxi(0, championship_day() - day)


func championship_rounds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var taken := _taken()
	for i in 3:
		var f := _grunt_fight("championship", "even", hash("%d_champ_%d" % [run_seed, i]), championship_level + i * qualifier_level_step, taken)
		taken.append(f.grunt.first)
		out.append(f)
	out.append({kind = "championship", tier = "hard", enemy = elite, level = 1})
	out.append({kind = "championship", tier = "hard", enemy = boss, level = 1})
	return out


## Today's three Arena cards, three fresh grunts: Easy (base − 1, min 1), Even (= base), Hard (+1 or +2).
## The base is your level, but never below the calendar's floor (rival_level()).
func arena_offers() -> Array[Dictionary]:
	var rng := SeededRng.stream(run_seed, "arena_%d" % day)
	var hard_extra := 1 + (1 if rng.next() < 0.5 else 0)
	var b := rival_level()
	var levels := [maxi(1, b - 1), b, b + hard_extra]
	var out: Array[Dictionary] = []
	var taken := _taken()
	for i in 3:
		var f := _grunt_fight("arena", TIERS[i], hash("%d_arena_%d_%d" % [run_seed, day, i]), levels[i], taken)
		taken.append(f.grunt.first)
		out.append(f)
	return out


## The base rival level: your level, or the day's floor if that is higher (you still face tougher
## rivals when you keep losing).
func rival_level() -> int:
	return maxi(level, 1 + maxi(0, day - 2) / maxi(1, day_level_every))


func _grunt_fight(kind: String, tier: String, seed_: int, lvl: int, taken: PackedStringArray) -> Dictionary:
	var g := GruntGen.roll(seed_ & 0x7FFFFFFF, lvl, taken)
	return {kind = kind, tier = tier, enemy = g.id, grunt = g, level = lvl}


## First names fought on earlier days.
func _taken() -> PackedStringArray:
	var out := PackedStringArray()
	for n in met:
		if int(met[n]) < day:
			out.append(n)
	return out


## The rival of a fight before scaling: a rolled grunt, or a named rival from GameDB.
func enemy_def(fight: Dictionary) -> EnemyDef:
	if fight.has("grunt"):
		return GruntGen.enemy(fight.grunt, int(fight.get("level", 1)))
	return GameDB.enemy(fight.enemy)


## The 2D look of a fight's rival (ChefLook).
func look(fight: Dictionary) -> Dictionary:
	if fight.has("grunt"):
		return GruntGen.look(fight.grunt, int(fight.get("level", 1)))
	return ChefLook.named(fight.enemy)


## The named rival whose 3D model / portrait stands in for this fight's rival.
func stand_in(fight: Dictionary) -> String:
	return fight.grunt.base if fight.has("grunt") else String(fight.enemy)


## The fight the hub cannot skip: Tony on Day 1, the current round on Championship day. {} on free days.
func forced_fight() -> Dictionary:
	if status != "playing":
		return {}
	match phase():
		"tutorial":
			return {kind = "tutorial", tier = "even", enemy = tutorial_enemy, level = 1}
		"championship":
			return championship_rounds()[clampi(champ_round, 1, 5) - 1]
	return {}


func begin_fight(fight: Dictionary) -> void:
	current = fight.duplicate(true)
	duel_in_progress = true
	if fight.has("grunt"):
		met[fight.grunt.first] = day
	if fight.kind != "championship":
		run.confidence = run.max_confidence


## The VS intro plays before this fight: only for the named Head Chefs, every other duel goes
## straight to 3 · 2 · 1.
func has_vs_intro() -> bool:
	return current.get("enemy", "") in [elite, boss]


## Caption of the VS intro before the duel.
func vs_caption() -> String:
	return "ROUND 1 · THE FIRST DUEL OF THE SEASON" if day == 1 and wins == 0 else "DAY %d · %d WINS SO FAR" % [day, wins]


## A loss in this fight ends the run (the duel result screen says so).
func loss_ends_run() -> bool:
	return current.get("kind") == "championship"


## Round number for the announcer ("ROUND N").
func fight_number() -> int:
	return champ_round if phase() == "championship" else wins + losses + 1


# ================================================================ rivals

## The rival for a fight, scaled to its level: {enemy: EnemyDef (a copy), deck: Array[CardDef], modifiers}.
func rival(fight: Dictionary) -> Dictionary:
	var base := enemy_def(fight)
	var lvl: int = fight.get("level", 1)
	var e: EnemyDef = base.duplicate()
	# The Day 1 tutorial is played at Easy HP.
	var tier: String = "easy" if fight.get("kind") == "tutorial" else fight.get("tier", "even")
	var hp_mult := float(tier_hp.get(tier, 1.0))
	var hit_mult := float(tier_pressure.get(tier, 1.0))
	if fight.get("enemy") == boss:
		hp_mult = boss_hp
		hit_mult = boss_pressure
	elif fight.get("enemy") == elite:
		hp_mult = elite_hp
		hit_mult = elite_pressure
	elif fight.get("kind") == "championship":
		if qualifier_hp > 0.0:
			hp_mult = qualifier_hp
		if qualifier_pressure > 0.0:
			hit_mult = qualifier_pressure
	e.confidence = roundi(base.confidence * hp_mult * (1.0 + rival_confidence_per_level * (lvl - 1)))
	e.pressure_scale = base.pressure_scale * hit_mult * (1.0 + rival_pressure_per_level * (lvl - 1))
	e.tips = reward_tips(fight)
	var deck: Array[CardDef] = []
	if base.deck:
		deck.assign(base.deck.cards)
	var rng := SeededRng.stream(run_seed, "rival_%d_%s" % [day * 10 + champ_round, fight.enemy])
	var extra: Array[CardDef] = []
	extra.assign(base.kitchen_pool if not base.kitchen_pool.is_empty() else Rewards.general_pool())
	for i in maxi(0, lvl - 1):
		if not extra.is_empty():
			deck.append(extra[rng.index(extra.size())])
	var mods := {}
	if lvl >= rival_modifier_level and fight.enemy != elite and fight.enemy != boss:
		var pool := GameDB.modifiers().filter(func(m: ModifierDef) -> bool: return not m.run_only and m.tag == "")
		if not pool.is_empty():
			mods[pool[rng.index(pool.size())].id] = 1
	return {enemy = e, deck = deck, modifiers = mods}


func reward_tips(fight: Dictionary) -> int:
	return tutorial_tips if fight.get("kind") == "tutorial" else int(win_tips.get(fight.get("tier", "even"), 0))


func reward_xp(fight: Dictionary) -> int:
	return tutorial_xp if fight.get("kind") == "tutorial" else int(win_xp.get(fight.get("tier", "even"), 0))


# ================================================================ duels

## Extra Duel opts for the player's level and run modifiers and the scaled rival. Outside the
## Championship Confidence is full for every duel, so Chef's Flow never offers Second Wind there.
func duel_opts(r: Dictionary) -> Dictionary:
	var no_offer := PackedStringArray() if current.get("kind") == "championship" else PackedStringArray(["second_wind"])
	var opening := GameDB.starter_kitchen(run.kitchen).opening
	if opening.is_empty():
		opening = tutorial_opening
	return {player_modifiers = run_mods.duplicate(), player_hand_size = hand_size(),
			player_max_heat = max_heat(), enemy_deck = r.deck, enemy_modifiers = r.modifiers,
			player_no_offer = no_offer,
			player_opening = opening if current.get("kind") == "tutorial" else PackedStringArray()}


## Last changes to the Duel opts, after Main and duel_opts() set theirs (the Gauntlet adds its Boss Rule).
func adjust_opts(_opts: Dictionary) -> void:
	pass


func hand_size() -> int:
	return Duel.HAND_SIZE + (1 if level >= draw_level else 0)


func max_heat() -> int:
	return Duel.MAX_HEAT + (1 if level >= heat_level else 0)


## Settle the finished duel. Returns {won, tips, xp, lost_tips, level_ups, card_reward, card_picks, healed}.
func settle(d: Duel) -> Dictionary:
	run.finish_duel(d)
	return _settle(d.phase == "won")


## The game was closed during a duel (GDD §5.9): that duel counts as lost.
func forfeit() -> Dictionary:
	if not duel_in_progress:
		return {}
	return _settle(false)


func _settle(won: bool) -> Dictionary:
	var fight := current
	var res := {won = won, tips = 0, xp = 0, lost_tips = 0, level_ups = 0, card_reward = false, card_picks = 0, healed = 0,
			kind = fight.get("kind", ""), tier = fight.get("tier", "")}
	duel_in_progress = false
	current = {}
	var before := level
	if won:
		wins += 1
		res.tips = reward_tips(fight)
		res.xp = reward_xp(fight)
		run.add_tips(res.tips)
		tips_earned += res.tips
		if fight.get("kind") == "arena":
			res.card_picks = int(card_picks.get(fight.get("tier", "even"), 0))
		res.card_reward = res.card_picks > 0
	else:
		losses += 1
		res.xp = loss_xp
	add_xp(res.xp)
	res.level_ups = level - before
	if fight.get("kind") == "championship":
		if not won:
			status = "over"
			return res
		champ_round += 1
		if champ_round > 5:
			status = "won"
			return res
		res.healed = run.heal(roundi(run.max_confidence * championship_heal))
		return res
	if not won:
		res.lost_tips = floori(run.tips * (hard_loss_tips_fraction if fight.get("tier") == "hard" else loss_tips_fraction))
		run.tips -= res.lost_tips
	_next_day()
	return res


func _next_day() -> void:
	day += 1
	bought_today = PackedInt32Array()
	if phase() == "championship":
		champ_round = 1
		championship_level = rival_level()
		run.confidence = run.max_confidence


# ================================================================ levels (GDD §5.5)

func xp_for_next() -> int:
	return xp_first + xp_step * (level - 1)


## XP in; level-ups go up as many times as the XP allows (+max Confidence now, the modifier pick
## is queued in pending_level_ups for the UI).
func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_for_next():
		xp -= xp_for_next()
		level += 1
		pending_level_ups += 1
		run.change_max_confidence(level_confidence)


## Three run modifiers to pick from for the next pending level-up. Same rules as a Chef's Flow
## offer (Duel._make_offer): never a non-stackable one you own, never Free Move (the calendar plays
## the Combo Stack: nothing to move), never one made for a tag your deck does not use.
func level_up_offer() -> Array[ModifierDef]:
	var rng := SeededRng.stream(run_seed, "levelup_%d" % (level - pending_level_ups + 1))
	var build := deck_build_tags()
	var pool: Array[ModifierDef] = []
	for m in GameDB.modifiers():
		if not m.stackable and run_mods.has(m.id):
			continue
		if m.id == "free_move" or (m.tag != "" and not build.has(m.tag)):
			continue
		pool.append(m)
	var out: Array[ModifierDef] = []
	while out.size() < 3 and not pool.is_empty():
		out.append(pool.pop_at(rng.index(pool.size())))
	return out


## Ingredient tags the run's deck leans on (3+ cards), like Duel.build_tags in a duel.
func deck_build_tags() -> Dictionary:
	var count := {}
	for c in run.deck:
		if c.is_ingredient():
			for t in c.tags:
				count[t] = count.get(t, 0) + 1
	var out := {}
	for t in count:
		if count[t] >= 3:
			out[t] = true
	return out


## Take a level-up pick ("" = skip). Clears one pending level-up either way.
func take_level_up(id: String) -> void:
	if pending_level_ups <= 0:
		return
	pending_level_ups -= 1
	if id != "":
		run_mods[id] = int(run_mods.get(id, 0)) + 1


## Card reward after an Arena win (card_picks per tier): 3 cards, one from the beaten rival's kitchen. After a
## Hard win one of them is hard_reward_rarity or rarer (GDD §5.3).
## `pick` = which of the fight's card_picks this is (0 first): each draws from its own stream, and only
## the first holds the Uncommon+ card.
func card_offer(enemy: EnemyDef, tier := "even", pick := 0) -> Array[Dictionary]:
	var rng := SeededRng.stream(run_seed, "reward_%d" % day if pick == 0 else "reward_%d_%d" % [day, pick])
	var rarity := hard_reward_rarity if tier == "hard" and pick == 0 else 0
	return Rewards.card_offer(run, enemy, rng, 3, 1.0, 2.0, rarity)


# ================================================================ Market (GDD §5.6)

func rarity_unlocked(r: int) -> bool:
	return level >= rarity_levels[clampi(r, 0, rarity_levels.size() - 1)]


## Today's stock: [{card, price, sold}]. Locked rarities never show up.
func market_stock() -> Array[Dictionary]:
	var rng := SeededRng.stream(run_seed, "market_%d" % day)
	var pool: Array[CardDef] = []
	for c in Rewards.general_pool(run):
		if rarity_unlocked(c.rarity):
			pool.append(c)
	var out: Array[Dictionary] = []
	while out.size() < market_cards and not pool.is_empty():
		var c: CardDef = pool.pop_at(rng.index(pool.size()))
		var span: Vector2i = card_prices[clampi(c.rarity, 0, card_prices.size() - 1)]
		var price := span.x + rng.index(span.y - span.x + 1)
		out.append({card = c, price = price, sold = bought_today.has(out.size())})
	return out


func buy_card(slot: int) -> bool:
	var stock := market_stock()
	if slot < 0 or slot >= stock.size() or stock[slot].sold or not run.spend_tips(stock[slot].price):
		return false
	run.add_card(stock[slot].card)
	bought_today.append(slot)
	return true


func tools_for_sale() -> Array[ToolDef]:
	var out: Array[ToolDef] = []
	out.assign(GameDB.tools().filter(func(t: ToolDef) -> bool: return not run.has_tool(t.id)))
	return out


func buy_tool(id: String) -> bool:
	if run.has_tool(id) or not run.spend_tips(tool_price):
		return false
	return run.add_tool(id)


# ================================================================ Bookshop

## Books you do not own: [{book, price, sale}]. One random book is on sale each day.
func books_for_sale() -> Array[Dictionary]:
	var rng := SeededRng.stream(run_seed, "books_%d" % day)
	var left: Array[BookDef] = []
	for id in GameDB.ALL_BOOKS:
		if not run.has_book(id):
			left.append(GameDB.book(id))
	var sale_i := rng.index(maxi(1, left.size()))
	var out: Array[Dictionary] = []
	for i in left.size():
		var price := book_prices.x + rng.index(book_prices.y - book_prices.x + 1)
		if i == sale_i:
			price = roundi(price * (1.0 - book_sale))
		out.append({book = left[i], price = price, sale = i == sale_i})
	return out


func buy_book(id: String) -> bool:
	for o in books_for_sale():
		if o.book.id == id:
			return run.spend_tips(o.price) and run.add_book(id)
	return false


## Rival Notes (GDD §5.4): reveal the Elite's or the Boss's weakness. Sold from notes_from_day.
func notes_for_sale() -> PackedStringArray:
	var out := PackedStringArray()
	if day < notes_from_day:
		return out
	for id in [elite, boss]:
		if not scouted.has(id):
			out.append(id)
	return out


func buy_notes(id: String) -> bool:
	if not notes_for_sale().has(id) or not run.spend_tips(notes_price):
		return false
	scouted.append(id)
	return true


# ================================================================ Practice Kitchen

func removal_cost() -> int:
	return removal_price + removal_step * removals


func can_remove_today() -> bool:
	return removed_on_day != day and run.deck.size() > 5


func remove_card(card: CardDef) -> bool:
	if not can_remove_today() or not run.can_afford(removal_cost()) or not run.remove_card(card):
		return false
	run.spend_tips(removal_cost())
	removals += 1
	removed_on_day = day
	return true


# ================================================================ save (GDD §5.9)

func to_dict() -> Dictionary:
	return {version = SAVE_VERSION, run = run.to_dict(), run_seed = run_seed, day = day, level = level, xp = xp,
			run_mods = run_mods.duplicate(), pending_level_ups = pending_level_ups, wins = wins, losses = losses,
			champ_round = champ_round, championship_level = championship_level, status = status, current = current.duplicate(),
			duel_in_progress = duel_in_progress, bought_today = bought_today, scouted = scouted,
			removals = removals, removed_on_day = removed_on_day, tips_earned = tips_earned, met = met.duplicate()}


## Rebuild a saved run onto `s` (a Season that already carries the tuning). False if the data is unusable.
static func restore(s: Season, data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_VERSION or not data.has("run"):
		return false
	s.run = RunState.from_dict(data.run)
	s.run.pay_rival_tips = false
	s.run.loss_ends_run = false
	s.run_seed = int(data.run_seed)
	s.day = int(data.day)
	s.level = int(data.level)
	s.xp = int(data.xp)
	s.run_mods = Dictionary(data.run_mods).duplicate()
	s.pending_level_ups = int(data.pending_level_ups)
	s.wins = int(data.wins)
	s.losses = int(data.losses)
	s.champ_round = int(data.champ_round)
	s.championship_level = int(data.championship_level)
	s.status = String(data.status)
	s.current = Dictionary(data.current).duplicate()
	s.duel_in_progress = bool(data.duel_in_progress)
	s.bought_today = PackedInt32Array(data.bought_today)
	s.scouted = PackedStringArray(data.scouted)
	s.removals = int(data.removals)
	s.removed_on_day = int(data.removed_on_day)
	s.tips_earned = int(data.get("tips_earned", 0))
	s.met = Dictionary(data.get("met", {})).duplicate()
	return true
