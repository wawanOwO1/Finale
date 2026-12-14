class_name Gauntlet
extends Season
## The Gauntlet (GAUNTLET.md, GDD §5.11): 3 Antes of Small table → Big table → Head Chef. Full
## Confidence at every table, one loss ends the run, Tips and the street's shops after each win, Small
## and Big tables can be skipped for a Tag, every Head Chef plays one Boss Rule.
##
## Built on Season so the duel setup, shops, level-ups and screens keep working: `day` is the table
## number (1-9), so the seeded streams, the Market stock and the once-a-day removal are per table.
## Pure rules, no nodes: the GauntletDirector node holds one with its Inspector tuning copied in.

const BLINDS: PackedStringArray = ["small", "big", "boss"]
const BLIND_NAMES := {small = "Small table", big = "Big table", boss = "Head Chef"}
const ANTES := 3
## Skip Tags: [name, text].
const TAGS := {
	cash = ["Tip Jar", "+%d Tips now"],
	tough = ["Thick Apron", "+%d max Confidence"],
	double = ["Big Tipper", "Double Tips on your next win"],
	trim = ["Clean Slate", "Your next card removal is free"],
	pantry = ["Secret Pantry", "Pick 1 of 3 cards now, one Uncommon or better"],
}
## Boss Rules: [name, text]. Each one is a Duel option (adjust_opts), so the duel needs no change.
const RULES := {
	small_burner = ["Small Burner", "Overcook cap −4"],
	short_staffed = ["Short Staffed", "Draw 1 card less per turn"],
	hot_kitchen = ["Hot Kitchen", "Held food heats +1 more per turn"],
	strict = ["Strict Inspector", "A burnt Counter costs double"],
	rowdy = ["Rowdy Kitchen", "Knock, Splash and Heckle come much more often"],
	heavy_hands = ["Heavy Hands", "Knock takes 1 more card, Splash adds 2 more Overcook"],
}

# ---------------------------------------------------------------- tuning (GauntletDirector copies its Inspector values in)
var head_chefs := PackedStringArray(["rosa", "elodie", "bruno"])
## Head Chef HP and hit multipliers per Ante (instead of a tier's).
var head_hp := PackedFloat32Array([3.0, 6.0, 4.5])
var head_pressure := PackedFloat32Array([0.9, 1.4, 1.0])
var table_tips := {small = 40, big = 70, boss = 140}
var table_cards := {small = 0, big = 1, boss = 1}
var tag_tips := 60
var tag_confidence := 10

# ---------------------------------------------------------------- state
var ante := 1
## The table being played in this Ante: 0 Small, 1 Big, 2 Head Chef.
var table := 0
## How each finished table of this Ante went: "won" or "skipped".
var table_states := PackedStringArray()
## Tags waiting to be used: "double", "trim".
var tags := PackedStringArray()
var skipped := 0


static func start_gauntlet(run_: RunState, seed_: int) -> Gauntlet:
	var g := Gauntlet.new()
	g.run = run_
	g.run_seed = seed_
	run_.pay_rival_tips = false
	run_.loss_ends_run = false
	return g


# ================================================================ tables

## The three tables of an Ante: {kind, tier (= blind), blind, enemy, level, ante, index, tag | rule}.
## The same every time it is asked (a stream per Ante), so the posters never change mid-Ante.
func ante_tables(a := ante) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var taken := _taken_before(a)
	for i in BLINDS.size():
		var blind := BLINDS[i]
		var f: Dictionary
		if blind == "boss":
			f = {kind = "gauntlet", tier = "boss", enemy = head_chefs[(a - 1) % head_chefs.size()], level = 1,
					rule = ante_rule(a)}
		elif a == 1 and i == 0:
			f = {kind = "tutorial", tier = "small", enemy = tutorial_enemy, level = 1}
		else:
			f = _grunt_fight("gauntlet", blind, hash("%d_gauntlet_%d_%d" % [run_seed, a, i]), 2 * a - 1 + i, taken)
			taken.append(f.grunt.first)
		f.blind = blind
		f.ante = a
		f.index = i
		if blind != "boss":
			f.tag = skip_tag(a, i)
		out.append(f)
	return out


func current_table() -> Dictionary:
	return ante_tables()[table]


func blind() -> String:
	return BLINDS[clampi(table, 0, 2)]


func can_skip() -> bool:
	var f := current_table()
	return status == "playing" and f.blind != "boss" and f.kind != "tutorial"


## The Boss Rule of an Ante: 3 different rules per run, in a seeded order.
func ante_rule(a: int) -> String:
	var rng := SeededRng.stream(run_seed, "gauntlet_rules")
	var pool := RULES.keys()
	pool.sort()
	var order: Array = []
	while not pool.is_empty():
		order.append(pool.pop_at(rng.index(pool.size())))
	return order[(a - 1) % order.size()]


func skip_tag(a: int, i: int) -> String:
	var keys := TAGS.keys()
	keys.sort()
	return keys[SeededRng.stream(run_seed, "gauntlet_tag_%d_%d" % [a, i]).index(keys.size())]


static func tag_text(id: String, g: Gauntlet = null) -> String:
	var t: String = TAGS[id][1]
	if g and id == "cash":
		return t % g.tag_tips
	if g and id == "tough":
		return t % g.tag_confidence
	return t


## Grunt names met in earlier Antes (this Ante's own grunts stay on their posters).
func _taken_before(a: int) -> PackedStringArray:
	var out := PackedStringArray()
	for n in met:
		if int(met[n]) < a:
			out.append(n)
	return out


func forced_fight() -> Dictionary:
	return current_table() if status == "playing" else {}


func begin_fight(fight: Dictionary) -> void:
	super(fight)
	if fight.has("grunt"):
		met[fight.grunt.first] = ante
	run.confidence = run.max_confidence


func fight_number() -> int:
	return day


func vs_caption() -> String:
	var f := current
	if f.get("kind") == "tutorial":
		return "ANTE 1 · YOUR FIRST DUEL"
	return "ANTE %d OF %d · %s" % [f.get("ante", ante), ANTES, String(BLIND_NAMES.get(f.get("blind", ""), "")).to_upper()]


func fight_label(f: Dictionary) -> String:
	if f.get("blind") == "boss":
		return "HEAD CHEF  ·  Ante %d" % f.get("ante", ante)
	return "%s  ·  Level %d" % [String(BLIND_NAMES.get(f.get("blind", ""), "")).to_upper(), f.get("level", 1)]


func loss_ends_run() -> bool:
	return true


# ================================================================ rivals and duels

func rival(fight: Dictionary) -> Dictionary:
	var r := super(fight)
	if fight.get("blind") == "boss":
		var base := enemy_def(fight)
		var i := clampi(int(fight.get("ante", ante)) - 1, 0, head_hp.size() - 1)
		r.enemy.confidence = roundi(base.confidence * head_hp[i])
		r.enemy.pressure_scale = base.pressure_scale * head_pressure[mini(i, head_pressure.size() - 1)]
	return r


func reward_tips(fight: Dictionary) -> int:
	return int(table_tips.get(fight.get("blind", "small"), 0))


func reward_xp(_fight: Dictionary) -> int:
	return 0


## The Head Chef's Boss Rule, on top of Main's duel options (call after duel_opts is merged in).
func adjust_opts(opts: Dictionary) -> void:
	match String(current.get("rule", "")):
		"small_burner":
			opts.overcook_cap = int(opts.get("overcook_cap", Duel.OVERCOOK_CAP)) - 4
		"short_staffed":
			opts.player_hand_size = int(opts.get("player_hand_size", Duel.HAND_SIZE)) - 1
		"hot_kitchen":
			opts.hold_overcook = int(opts.get("hold_overcook", Duel.HOLD_OVERCOOK)) + 1
		"strict":
			opts.burn_penalty = int(opts.get("burn_penalty", Duel.BURN_PENALTY)) * 2
		"rowdy":
			opts.intent_chance = minf(1.0, float(opts.get("intent_chance", Duel.INTENT_CHANCE)) + 0.3)
			opts.intent_greedy_chance = minf(1.0, float(opts.get("intent_greedy_chance", Duel.INTENT_GREEDY_CHANCE)) + 0.25)
		"heavy_hands":
			opts.knock_cards = int(opts.get("knock_cards", Duel.KNOCK_CARDS)) + 1
			opts.splash_overcook = int(opts.get("splash_overcook", Duel.SPLASH_OVERCOOK)) + 2


# ================================================================ results

## Settle a duel. Returns Season's keys plus blind, doubled and final (the run's last table was won).
func _settle(won: bool) -> Dictionary:
	var fight := current
	var res := {won = won, tips = 0, xp = 0, lost_tips = 0, level_ups = 0, card_reward = false, card_picks = 0,
			healed = 0, kind = fight.get("kind", ""), tier = fight.get("tier", ""), blind = fight.get("blind", ""),
			doubled = false, final = false}
	duel_in_progress = false
	current = {}
	if not won:
		losses += 1
		status = "over"
		return res
	wins += 1
	var tips := reward_tips(fight)
	if tags.has("double"):
		tags.remove_at(tags.find("double"))
		tips *= 2
		res.doubled = true
	res.tips = tips
	run.add_tips(tips)
	tips_earned += tips
	res.card_picks = int(table_cards.get(res.blind, 0))
	res.card_reward = res.card_picks > 0
	if res.blind == "boss":
		level += 1
		pending_level_ups += 1
		run.change_max_confidence(level_confidence)
		res.level_ups = 1
	_advance("won")
	if res.blind == "boss" and int(fight.get("ante", ante)) >= ANTES:
		status = "won"
		res.final = true
	return res


## Skip the current table for its Tag. Returns the Tag id ("pantry" = show pantry_offer() now).
func skip() -> String:
	if not can_skip():
		return ""
	var tag: String = current_table().tag
	skipped += 1
	match tag:
		"cash":
			run.add_tips(tag_tips)
			tips_earned += tag_tips
		"tough":
			run.change_max_confidence(tag_confidence)
			run.confidence = run.max_confidence
		"double", "trim":
			tags.append(tag)
	_advance("skipped")
	return tag


## Secret Pantry: 3 cards, the first Uncommon or better.
func pantry_offer() -> Array[Dictionary]:
	return Rewards.card_offer(run, null, SeededRng.stream(run_seed, "pantry_%d" % day), 3, 0.0, 2.0, 1)


func _advance(state: String) -> void:
	table_states.append(state)
	day += 1
	bought_today = PackedInt32Array()
	table += 1
	if table >= BLINDS.size() and ante < ANTES:
		ante += 1
		table = 0
		table_states = PackedStringArray()


## Head Chef card picks hold one Uncommon or better (Season gives that to "hard").
func card_offer(enemy: EnemyDef, tier := "even", pick := 0) -> Array[Dictionary]:
	return super(enemy, "hard" if tier == "boss" else "even", pick)


# ================================================================ shops

## No Rival Notes in the Gauntlet: the Ante screen already shows every rival.
func notes_for_sale() -> PackedStringArray:
	return PackedStringArray()


func removal_cost() -> int:
	return 0 if tags.has("trim") else super()


func remove_card(card: CardDef) -> bool:
	var free := tags.has("trim")
	if not super(card):
		return false
	if free:
		tags.remove_at(tags.find("trim"))
		removals -= 1
	return true


## Tables cleared (won or skipped), 9 = Champion.
func tables_cleared() -> int:
	return day - 1
