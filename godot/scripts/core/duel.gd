class_name Duel
extends RefCounted
## Duel state machine (GDD §4). Pure logic: no nodes, no rendering.
## The UI calls play / serve / end_turn and redraws on `changed`; visuals (stage, VFX, audio)
## listen to the other signals. The logic never depends on who listens (GDD §9).
##
## Symmetric (GRAND_DESIGN §2): each side has a Kitchen (hand, deck, stations, Hype, Heat) and
## every action takes a `side` ("player" | "enemy", default "player"). A side may only act on
## its own turn (phase == side). The player-only fields below (hand, stations, hype, …) are
## shortcuts to the player's Kitchen so the HUD and tests read them as before.

signal turn_started(turn: int)
## side: "player" | "enemy" (who acted) in every signal below that has it.
signal card_played(side: String, card: CardInstance)
## `recipe` is null for an Improvised Dish. `pressure` = what the Serve took off the other side.
signal dish_served(side: String, recipe: RecipeDef, pressure: int, quality: int, count: int)
## target: "player" | "enemy"
signal pressure_dealt(target: String, amount: int, blocked: int)
## source: "pressure" | "spicy"
signal confidence_lost(target: String, amount: int, source: String)
signal composure_gained(target: String, amount: int)
signal enemy_acted(intent: IntentDef)
signal status_applied(target: String, status: String, amount: int)
signal signature_ready(side: String)
signal signature_served(side: String, dish: String)
## Emitted before the effects so the dish reveal plays ahead of the damage numbers.
signal dish_revealed(side: String, recipe: RecipeDef, perfect: bool, signature: bool, burnt: bool)
## winner: "player" | "enemy"
signal duel_ended(winner: String)
## Mise en Place (GRAND_DESIGN §4.2): a hand with nothing to place traded `given_back` (a
## Technique, back into the draw pile) for `drawn` (the top ingredient of the draw pile).
signal mise_en_place(side: String, drawn: CardInstance, given_back: CardInstance)
## Chef's Flow (GRAND_DESIGN §5): a Perfect Serve filled the meter. The player picks with
## pick_modifier(); the rival picks on its own (then modifier_gained follows at once).
signal flow_offer(side: String, choices: Array[ModifierDef])
signal modifier_gained(side: String, modifier: ModifierDef, stacks: int)
## Cuisine (GDD §4.11): a recipe Serve met the rival's traits. kind: "weak" | "home" | "known".
## Emitted after dish_revealed, before the effects land.
signal cuisine_reacted(side: String, recipe: RecipeDef, kind: String)
## The rival's weakness changed mid-duel. reason: "studied" (Élodie, now none) | "phase2" (Bruno).
signal weakness_shifted(reason: String, cuisine: String)
## `count` cards just moved from the draw pile to `side`'s hand (turn start, draw effects).
signal cards_drawn(side: String, count: int)
## A rival gimmick fired (LEVEL_DESIGN.md §3): "showtime" (Marco's held stack, amount = bonus),
## "crowded" (Élodie Rattles you), "flare" (Bruno Burns you), "phase2" (Bruno gets serious).
signal gimmick(kind: String, amount: int)
## Combo Stack (GDD §4.5): a Counter Serve was scored. `score` is combo_score()'s Dictionary.
## Emitted right before dish_revealed (so the dish banner can show the formula), before the effects land.
signal combo_scored(side: String, score: Dictionary)
## Overcook reached the cap (GDD §4.4): the Counter is On Fire until it is served or cleared.
signal counter_on_fire(side: String)
## End Turn while On Fire: `cards` went to the discard pile and `side` lost `penalty` Confidence.
signal counter_burned(side: String, cards: int, penalty: int)
## The rival telegraphed a disruption for its next turn (GDD §4.9): "knock" | "splash" | "heckle".
signal intent_telegraphed(kind: String)
## The telegraphed disruption landed at the start of the rival's turn. amount 0 = it missed.
signal disruption(kind: String, amount: int)
signal changed

## Apis's starting Confidence (GDD §4.1). Tuned in phase G with tests/balance.gd.
const PLAYER_CONFIDENCE := 100
const MAX_HEAT := 3
const HAND_SIZE := 5
## Station Stack (ART_DIRECTION §6): two columns, each stacks up to 6 ingredients in order.
const STATIONS := 2
const STATION_SIZE := 6
const SERVE_COST := 1
const MAX_HYPE := 100
## Station starts with the recipe's steps in Recipe Book order (Perfect). Any other order = Cooked ×1.
const PERFECT_ORDER_MULT := 1.5
## Salt for the rival's shuffle stream, derived from the duel seed.
const ENEMY_RNG_SALT := 0x5bd1e995
## Anti-clump shuffle (GRAND_DESIGN §4.2): this many Techniques among the top CLUMP_WINDOW
## cards of a fresh shuffle counts as a clump and is reshuffled, at most CLUMP_RETRIES times.
const CLUMP_TECHNIQUES := 4
const CLUMP_WINDOW := 5
const CLUMP_RETRIES := 3
## Chef's Flow thresholds for Apis (rivals set theirs in EnemyDef.flow_thresholds).
const PLAYER_FLOW: PackedInt32Array = [1, 2, 3]
## Offer slot 3 is Rare this often (GRAND_DESIGN §5.2); 3 offers without one guarantee it.
const RARE_CHANCE := 0.25
const RARE_PITY := 3
const PICK_FIRST := "Pick a modifier first."
## Cuisine defaults (GDD §4.11); Main's Inspector overrides them through the duel opts.
## Flat, added after every multiplier, so Perfect × Signature never snowballs.
const WEAKNESS_BONUS := 6
const SPECIALTY_PENALTY := 6
const WEAKNESS_HYPE := 10
const STUMPED_HEAT := 1
## Combo Stack defaults (GDD §4.3–4.5, §4.9); Main's Inspector overrides them through the duel opts.
const COUNTER_SIZE := 12
const OVERCOOK_CAP := 12
const HOLD_OVERCOOK := 2
const BURN_PENALTY := 5
const CHAIN_MULT := 1.5
const KNOCK_CARDS := 2
const SPLASH_OVERCOOK := 3
const INTENT_CHANCE := 0.25
const INTENT_GREEDY_CHANCE := 0.6
const INTENT_GREEDY_AT := 6
const INTENTS: PackedStringArray = ["knock", "splash", "heckle"]

## Signature Dish (GDD §4.5): appears in hand when Hype is full, once per duel.
static var SIGNATURE_CARD: CardDef = _make_signature_card()


class Fighter:
	var confidence: int
	var max_confidence: int
	var composure := 0
	var heat := 0
	## status id -> stacks (> 0). Missing key = no status.
	var statuses := {}

	func _init(confidence_: int, max_confidence_: int) -> void:
		confidence = confidence_
		max_confidence = max_confidence_

	func stacks(id: String) -> int:
		return statuses.get(id, 0)


var player: Fighter
var enemy: Fighter
var enemy_def: EnemyDef
## side -> Kitchen
var kitchens := {}

## The duel's seed. Every RNG stream (shuffles, AI tie-breaks, later the modifier offers) is
## derived from it, so one seed reproduces the whole duel (GRAND_DESIGN §4.3).
var duel_seed := 0
var turn := 0
## "player" | "enemy" | "won" | "lost"
var phase := "player"
## Newest last; the HUD shows the tail.
var log_lines: PackedStringArray = []

# ---- Player Kitchen shortcuts (HUD, tests). Use kitchen("enemy") for the rival's.
var recipes: Array[RecipeDef]:
	get: return kitchens.player.recipes
	set(v): kitchens.player.recipes = v
var draw_pile: Array[CardInstance]:
	get: return kitchens.player.draw_pile
	set(v): kitchens.player.draw_pile = v
var hand: Array[CardInstance]:
	get: return kitchens.player.hand
	set(v): kitchens.player.hand = v
var discard: Array[CardInstance]:
	get: return kitchens.player.discard
	set(v): kitchens.player.discard = v
var exhausted: Array[CardInstance]:
	get: return kitchens.player.exhausted
var stations: Array:
	get: return kitchens.player.stations
var last_served_station: int:
	get: return kitchens.player.last_served_station
var hype: int:
	get: return kitchens.player.hype
	set(v): kitchens.player.hype = v
var served_this_turn: bool:
	get: return kitchens.player.served_this_turn
var moved_this_turn: bool:
	get: return kitchens.player.moved_this_turn
var signature_given: bool:
	get: return kitchens.player.signature_given
var signature_armed: bool:
	get: return kitchens.player.signature_armed

## Cuisine tunables (GDD §4.11), from opts or the defaults above.
var weakness_bonus := WEAKNESS_BONUS
var specialty_penalty := SPECIALTY_PENALTY
var weakness_hype := WEAKNESS_HYPE
var stumped_heat := STUMPED_HEAT
## Run balance (LEVEL_DESIGN.md §5): the rival's Pressure × this (1 = as built). A run is 5 fights on one
## Confidence bar, so rivals hit softer than a one-off duel would need.
var rival_pressure := 1.0
## The player's run Reputation (a cuisine, "" = none yet). Only rivals that know_reputation use it.
var reputation := ""
## Apis's Kitchen Tool ids (from the run, GDD §6.4). Rivals hold none.
var tools: PackedStringArray = []
## Times the player hit the rival's weakness this duel (Élodie studies it).
var weakness_hits := 0
## The player's Cooked/Perfect recipe Serves this duel, cuisine -> count (HOME not counted).
## RunState adds it to the run tally for Reputation.
var cuisine_serves := {}
var _studied := false
var _phase2 := false
## Rival gimmicks: turn starts each rival Station's stack has survived (Showtime), rival turns so far (flare).
var held_turns: Array[int] = [0, 0]
var rival_turns := 0
## Combo Stack tunables (opts or the defaults above).
var overcook_cap := OVERCOOK_CAP
var hold_overcook := HOLD_OVERCOOK
var burn_penalty := BURN_PENALTY
var knock_cards := KNOCK_CARDS
var splash_overcook := SPLASH_OVERCOOK
var intent_chance := INTENT_CHANCE
var intent_greedy_chance := INTENT_GREEDY_CHANCE
var intent_greedy_at := INTENT_GREEDY_AT
## Modifier ids never offered to Apis in this duel (opts.player_no_offer): the calendar leaves out
## Second Wind on free days, where Confidence is full for every duel anyway (GDD §5.3).
var player_no_offer := PackedStringArray()
## The disruption the rival telegraphed for its next turn ("" = none). Public: the HUD shows it.
var rival_intent := ""
var _intent_rng: SeededRng

var _intent_index := 0
## Rival turn: actions still to play this turn, and whether its start / end already ran.
var _enemy_queue: Array[Dictionary] = []
var _enemy_started := false
var _enemy_ended := false
## Drafting rival: the decided-but-not-played next action (RivalAI.choose), and steps this turn.
var _ai_next := {}
var _ai_steps := 0
var _next_uid := 0


## opts: { confidence, max_confidence, hype, seed, player_flow: PackedInt32Array,
##         enemy_deck: Array[CardDef], enemy_recipes: Array[RecipeDef], reputation: String,
##         tools: PackedStringArray (Apis's Kitchen Tools), weakness_bonus, specialty_penalty, weakness_hype, stumped_heat,
##         player_hand_size, player_max_heat, player_modifiers / enemy_modifiers: {id: stacks},
##         combo (Apis cooks on one Counter, GDD §4.3; default false = the old two stations),
##         rival_hp_mult (rival Confidence × this), overcook_cap, hold_overcook, burn_penalty,
##         knock_cards, splash_overcook, intent_chance, intent_greedy_chance, intent_greedy_at,
##         player_no_offer (modifier ids Apis is never offered),
##         player_opening (card ids put on top of Apis's draw pile, the Day 1 tutorial hand) } — all optional. A drafting rival (EnemyDef with a
## deck and an AI profile) brings its own deck, books, Heat and hand size; enemy_deck /
## enemy_recipes override them (tests).
func _init(deck: Array[CardDef], enemy_def_: EnemyDef, recipes_: Array[RecipeDef], opts := {}) -> void:
	var rng_seed: int = opts.get("seed", int(Time.get_unix_time_from_system() * 1000.0))
	var max_conf: int = opts.get("max_confidence", PLAYER_CONFIDENCE)
	player = Fighter.new(opts.get("confidence", max_conf), max_conf)
	enemy_def = enemy_def_
	# Combo Stack hits far harder, so rivals get far more Confidence (GDD §4.1, HP v2).
	var rival_conf := maxi(1, roundi(enemy_def.confidence * float(opts.get("rival_hp_mult", 1.0))))
	enemy = Fighter.new(rival_conf, rival_conf)
	duel_seed = rng_seed
	overcook_cap = opts.get("overcook_cap", OVERCOOK_CAP)
	hold_overcook = opts.get("hold_overcook", HOLD_OVERCOOK)
	burn_penalty = opts.get("burn_penalty", BURN_PENALTY)
	knock_cards = opts.get("knock_cards", KNOCK_CARDS)
	splash_overcook = opts.get("splash_overcook", SPLASH_OVERCOOK)
	intent_chance = opts.get("intent_chance", INTENT_CHANCE)
	intent_greedy_chance = opts.get("intent_greedy_chance", INTENT_GREEDY_CHANCE)
	intent_greedy_at = opts.get("intent_greedy_at", INTENT_GREEDY_AT)
	player_no_offer = PackedStringArray(opts.get("player_no_offer", PackedStringArray()))
	_intent_rng = SeededRng.stream(rng_seed, "intents")
	weakness_bonus = opts.get("weakness_bonus", WEAKNESS_BONUS)
	specialty_penalty = opts.get("specialty_penalty", SPECIALTY_PENALTY)
	weakness_hype = opts.get("weakness_hype", WEAKNESS_HYPE)
	stumped_heat = opts.get("stumped_heat", STUMPED_HEAT)
	rival_pressure = opts.get("rival_pressure", 1.0)
	reputation = opts.get("reputation", "")
	tools = PackedStringArray(opts.get("tools", PackedStringArray()))
	kitchens.player = Kitchen.new("player", player, SeededRng.new(rng_seed), bool(opts.get("combo", false)))
	kitchens.enemy = Kitchen.new("enemy", enemy, SeededRng.new(rng_seed ^ ENEMY_RNG_SALT))
	kitchens.player.ai_rng = SeededRng.stream(rng_seed, "ai_player")
	kitchens.enemy.ai_rng = SeededRng.stream(rng_seed, "ai_enemy")
	kitchens.player.offer_rng = SeededRng.stream(rng_seed, "offers")
	kitchens.enemy.offer_rng = SeededRng.stream(rng_seed, "offers_enemy")
	kitchens.player.flow_thresholds = opts.get("player_flow", PLAYER_FLOW)
	# Run stats (GDD §5.5): level milestones and the run modifiers picked on level-up, active from turn 1.
	kitchens.player.hand_size = opts.get("player_hand_size", HAND_SIZE)
	kitchens.player.max_heat = opts.get("player_max_heat", MAX_HEAT)
	for side: String in ["player", "enemy"]:
		var start_mods: Dictionary = opts.get(side + "_modifiers", {})
		for id: String in start_mods:
			kitchens[side].modifiers[id] = int(start_mods[id])
	if not enemy_def.flow_thresholds.is_empty():
		kitchens.enemy.flow_thresholds = enemy_def.flow_thresholds
	kitchens.player.recipes = recipes_
	var enemy_recipes: Array[RecipeDef] = []
	var enemy_deck: Array[CardDef] = []
	if enemy_def.drafts():
		enemy_recipes = GameDB.book_recipes(enemy_def.books)
		enemy_deck.assign(enemy_def.deck.cards)
		kitchens.enemy.max_heat = enemy_def.max_heat
		kitchens.enemy.hand_size = enemy_def.hand_size
	if opts.has("enemy_recipes"):
		enemy_recipes.assign(opts.enemy_recipes)
	if opts.has("enemy_deck"):
		enemy_deck.assign(opts.enemy_deck)
	kitchens.enemy.recipes = enemy_recipes
	_fill_deck("player", deck)
	_stack_opening(PackedStringArray(opts.get("player_opening", [])))
	_fill_deck("enemy", enemy_deck)
	_start_turn("player")
	# Starting Hype goes through _add_hype so a full meter hands out the Signature Dish.
	if opts.get("hype", 0) > 0:
		_add_hype(opts.hype, "player")


# ---------------------------------------------------------------- queries

func kitchen(side: String) -> Kitchen:
	return kitchens[side]


func fighter(side: String) -> Fighter:
	return player if side == "player" else enemy


func chef_name(side: String) -> String:
	return "Apis" if side == "player" else enemy_def.name


## The rival's next intent (old pattern AI). null for a drafting rival or an empty pattern.
func intent() -> IntentDef:
	var p := enemy_def.pattern
	if drafting() or p.is_empty():
		return null
	return p[_intent_index % p.size()]


## The rival drafts with its own Kitchen (GRAND_DESIGN §3) instead of the intent pattern.
func drafting() -> bool:
	return enemy_def.drafts()


## { ready: Array[RecipeDef], almost: Array[RecipeDef] } for one station.
func recipe_check(station := 0, side := "player") -> Dictionary:
	return RecipeMatch.check(kitchen(side).recipes, stack(station, side))


func stack(station: int, side := "player") -> Array[CardInstance]:
	return kitchen(side).stack(station)


## Order Ticket for one station (see RecipeMatch.ticket).
func ticket(station: int, side := "player") -> Dictionary:
	return RecipeMatch.ticket(kitchen(side).recipes, stack(station, side))


func ingredient_count(side := "player") -> int:
	return kitchen(side).ingredient_count()


## Where an ingredient goes when no station is given: a station whose recipe path it continues,
## else an empty station, else any station with room. -1 = all full.
func auto_station(card: CardInstance, side := "player") -> int:
	var k := kitchen(side)
	var n := k.stations.size()
	for i in n:
		var st := k.stack(i)
		if not st.is_empty() and st.size() < k.station_size and RecipeMatch.accepts_next(k.recipes, st, card):
			return i
	for i in n:
		if k.stack(i).is_empty():
			return i
	for i in n:
		if k.stack(i).size() < k.station_size:
			return i
	return -1


## Stations `side` cooks on (1 = the combo Counter, else STATIONS).
func station_count(side := "player") -> int:
	return kitchen(side).stations.size()


## Combo Stack (GDD §4.3): does `side` cook on one Counter scored Base × Mult?
func combo(side := "player") -> bool:
	return kitchen(side).combo


## Overcook reached the cap: End Turn now burns the Counter (GDD §4.4).
func on_fire(side := "player") -> bool:
	var k := kitchen(side)
	return k.combo and k.overcook >= overcook_cap and not k.stack(0).is_empty()


## Pressure after statuses: (base + attacker Focus) × 0.75 if attacker Flustered
## × 1.5 if defender Rattled, rounded down. Used for attacks and intent previews.
func pressure_from(attacker: String, base: int) -> int:
	var a := fighter(attacker)
	var d := fighter(_other(attacker))
	var v := float(base + a.stacks("focus"))
	if a.stacks("flustered") > 0:
		v *= 0.75
	if d.stacks("rattled") > 0:
		v *= 1.5
	if attacker == "enemy":
		v *= rival_scale()
	return maxi(0, floori(v))


## How hard the rival hits: the duel option rival_pressure × the rival's own pressure_scale.
## Scales their Pressure, the Spicy they put on Apis and their own Composure (LEVEL_DESIGN.md §5):
## a softer rival hits and blocks less, so duels stay short.
func rival_scale() -> float:
	return rival_pressure * enemy_def.pressure_scale


func over() -> bool:
	return phase == "won" or phase == "lost"


# ---------------------------------------------------------------- cuisine (GDD §4.11)

## The rival's current weakness: "" once studied, the phase-2 one after the switch, HOME = none.
func rival_weakness() -> String:
	if _studied:
		return ""
	var w := enemy_def.weakness_phase2 if _phase2 else enemy_def.weakness
	return "" if w == RecipeDef.HOME else w


func weakness_studied() -> bool:
	return _studied


## This rival treats your Reputation as an extra Specialty ("" = it does not apply).
func known_cuisine() -> String:
	if not enemy_def.knows_reputation or reputation == "" or reputation == RecipeDef.HOME:
		return ""
	return reputation


## What a recipe Serve by `side` would meet: "weak", "home", "known" or "" (neutral).
## Only the player's dishes react; the rival's own Serves are never changed.
func cuisine_reaction(recipe: RecipeDef, side := "player") -> String:
	if side != "player" or recipe == null or recipe.cuisine == RecipeDef.HOME:
		return ""
	var weak := recipe.cuisine == rival_weakness()
	var known := recipe.cuisine == known_cuisine()
	if weak and known:
		return ""  # They prepared for it, but still can't really cook it: cancels out.
	if weak:
		return "weak"
	if recipe.cuisine == enemy_def.specialty:
		return "home"
	if known:
		return "known"
	return ""


## Flat Pressure change for a reaction (after every multiplier).
func cuisine_pressure(kind: String) -> int:
	match kind:
		"weak":
			return weakness_bonus
		"home", "known":
			return -specialty_penalty
	return 0


## Kind of the rival's next step ("place", "serve", "attack", … or "end"), without playing it.
func enemy_next_kind() -> String:
	if phase != "enemy" or _enemy_ended:
		return "end"
	if drafting():
		return _peek_ai().kind
	return _enemy_queue[0].kind if not _enemy_queue.is_empty() else "end"


## Rival steps still queued this turn (0 = the next enemy_step ends the turn).
func enemy_actions_left() -> int:
	if phase != "enemy" or _enemy_ended:
		return 0
	if drafting():
		return 0 if _peek_ai().kind == "end" else 1
	return _enemy_queue.size()


# ---------------------------------------------------------------- checks

## { ok: bool, reason: String }
## station: target for an ingredient (-1 = auto_station). Ignored for techniques.
func can_play(uid: int, station := -1, side := "player") -> Dictionary:
	if phase != side:
		return _not_your_turn()
	if not kitchen(side).offer.is_empty():
		return _fail(PICK_FIRST)
	var k := kitchen(side)
	var i := k.hand_index(uid)
	if i < 0:
		return _fail("Card is not in hand.")
	var card := k.hand[i]
	if card.def.cost > k.fighter.heat:
		return _fail("Not enough Heat.")
	if card.def.is_ingredient():
		var s := station if station >= 0 else auto_station(card, side)
		if s < 0 or s >= k.stations.size() or k.stack(s).size() >= k.station_size:
			if k.combo:
				return _fail("The Counter is full.")
			return _fail("That station is full." if station >= 0 else "Every station is full.")
	return _ok()


func can_serve(station := 0, side := "player") -> Dictionary:
	if phase != side:
		return _not_your_turn()
	if not kitchen(side).offer.is_empty():
		return _fail(PICK_FIRST)
	var k := kitchen(side)
	if k.served_this_turn:
		return _fail("Already served this turn.")
	if station < 0 or station >= k.stations.size() or k.stack(station).is_empty():
		return _fail("The Counter is empty." if k.combo else "That station is empty.")
	if k.fighter.heat < SERVE_COST:
		return _fail("Not enough Heat.")
	return _ok()


## Move the top (newest) card of one station onto another. Once per turn, free.
func can_move(from: int, to: int, side := "player") -> Dictionary:
	if phase != side:
		return _not_your_turn()
	if not kitchen(side).offer.is_empty():
		return _fail(PICK_FIRST)
	var k := kitchen(side)
	if k.combo:
		return _fail("Cards on the Counter stay where they are.")
	if not _move_left(k):
		return _fail("Already moved a card this turn.")
	if from == to or from < 0 or to < 0 or from >= k.stations.size() or to >= k.stations.size():
		return _fail("Pick another station.")
	if k.stack(from).is_empty():
		return _fail("That station is empty.")
	if k.stack(to).size() >= k.station_size:
		return _fail("That station is full.")
	return _ok()


# ---------------------------------------------------------------- actions

func move_top(from: int, to: int, side := "player") -> Dictionary:
	var result := can_move(from, to, side)
	if not result.ok:
		return result
	var k := kitchen(side)
	var card: CardInstance = k.stack(from).pop_back()
	k.stack(to).append(card)
	_use_move(k)
	_say("%s moves to station %d." % [card.def.name, to + 1])
	changed.emit()
	return _ok()


## Throw a whole station into the discard pile. Free, but uses the turn's move.
func clear_station(station: int, side := "player") -> Dictionary:
	if phase != side:
		return _not_your_turn()
	if not kitchen(side).offer.is_empty():
		return _fail(PICK_FIRST)
	var k := kitchen(side)
	if not _move_left(k):
		return _fail("Already cleared this turn." if k.combo else "Already moved a card this turn.")
	if station < 0 or station >= k.stations.size() or k.stack(station).is_empty():
		return _fail("The Counter is empty." if k.combo else "That station is empty.")
	k.discard.append_array(k.stack(station))
	k.stack(station).clear()
	_use_move(k)
	if side == "enemy":
		held_turns[station] = 0
	if k.combo:
		k.overcook = 0
		_say("Counter cleared.")
	else:
		_say("Station %d cleared." % (station + 1))
	changed.emit()
	return _ok()


func play(uid: int, station := -1, side := "player") -> Dictionary:
	var result := can_play(uid, station, side)
	if not result.ok:
		return result
	var k := kitchen(side)
	var card: CardInstance = k.hand.pop_at(k.hand_index(uid))
	k.fighter.heat -= card.def.cost

	if card.def.is_ingredient():
		var s := station if station >= 0 else auto_station(card, side)
		k.stack(s).append(card)
		if k.combo:
			_say("%s goes on the Counter." % card.def.name)
			_add_overcook(side, 1)
		else:
			_say("%s goes on station %d." % [card.def.name, s + 1])
	else:
		(k.exhausted if card.def.exhaust else k.discard).append(card)
		_say("%s uses %s." % [chef_name(side), card.def.name])
	if card.def.special == "signature":
		k.signature_armed = true
		_say("Signature Dish ready! Next Serve ×2.")
	card_played.emit(side, card)
	_apply_effects(card.def.effects, 0, 1.0, side)
	if card.def.is_ingredient() and not over():
		if mods(side, "steady_hands") > 0:
			_gain_composure(side, int(GameDB.modifier("steady_hands").amount) * mods(side, "steady_hands"))
		if mods(side, "spice_whisperer") > 0 and card.def.tags.has("SPICE"):
			_add_status(_other(side), "spicy", int(GameDB.modifier("spice_whisperer").amount) * mods(side, "spice_whisperer"))
	changed.emit()
	return _ok()


## Serve one whole station. The game cooks the best matching dish (RecipeMatch.best_dish),
## the one its Order Ticket shows. Tests use serve_as() to force one.
func serve(station := 0, side := "player") -> Dictionary:
	var result := can_serve(station, side)
	if not result.ok:
		return result
	if combo(side):
		return _do_combo_serve(side)
	return _do_serve(RecipeMatch.best_dish(kitchen(side).recipes, stack(station, side)), station, side)


## Force a recipe by id, or "" for an Improvised Dish (tests / debug).
func serve_as(recipe_id: String, station := 0, side := "player") -> Dictionary:
	var result := can_serve(station, side)
	if not result.ok:
		return result
	if combo(side):
		return _do_combo_serve(side)
	var recipe: RecipeDef = null
	if recipe_id != "":
		for r: RecipeDef in recipe_check(station, side).ready:
			if r.id == recipe_id:
				recipe = r
		if recipe == null:
			return _fail("That recipe does not match the station.")
	return _do_serve(recipe, station, side)


# ---------------------------------------------------------------- turn flow (public)

## Ends the player's turn and hands it to the rival (phase "enemy"). The rival then acts one
## step at a time so the UI can pace it (GRAND_DESIGN §1):
##   end_turn() → begin_enemy_turn() → enemy_step() until kind "end" → start_player_turn()
## Tests and sims without animation call run_enemy_turn() for the whole rival turn.
func end_turn() -> Dictionary:
	if phase != "player":
		return _not_your_turn()
	if not kitchens.player.offer.is_empty():
		return _fail(PICK_FIRST)
	_end_turn_cleanup("player")
	if on_fire("player"):
		_burn_counter("player")
		if over():
			changed.emit()
			return _ok()
	phase = "enemy"
	_enemy_started = false
	_enemy_ended = false
	changed.emit()
	return _ok()


## Start of the rival's turn: the same start as Apis's (Composure fades, Spicy ticks, Heat,
## draw). A pattern rival then queues its intent's actions; a drafting rival decides one
## action at a time in enemy_step.
func begin_enemy_turn() -> void:
	if phase != "enemy" or _enemy_started:
		return
	_enemy_started = true
	_enemy_queue.clear()
	_ai_next = {}
	_ai_steps = 0
	_start_turn("enemy")
	if over():
		return
	_apply_rival_intent()
	var it := intent()
	if it:
		_say("%s: %s!" % [enemy_def.name, it.label])
		if it.has_attack():
			_enemy_queue.append({kind = "attack", base = it.attack})
		if it.block > 0:
			_enemy_queue.append({kind = "block", amount = it.block})
		if it.has_status():
			var side := "player" if it.status_target == IntentDef.StatusTarget.PLAYER else "enemy"
			_enemy_queue.append({kind = "status", status = it.status, amount = it.status_amount, target = side})
	changed.emit()


## Applies the rival's next action and returns it. "end" also closes the rival's turn (hand
## discarded, end-of-turn decay). "none" = not the rival's turn (or the duel ended mid-turn).
##   Pattern rival:  { kind: "attack", amount } | { kind: "block", amount } | { kind: "status", … }
##   Drafting rival: { kind: "place", station, card } | { kind: "technique", card }
##                   | { kind: "serve", station, recipe, perfect }
## `card` is for the visuals' timing only: the HUD never shows the rival's cards (GRAND_DESIGN §3.5).
func enemy_step() -> Dictionary:
	if phase != "enemy":
		return {kind = "none"}
	begin_enemy_turn()
	if over():
		return {kind = "none"}
	if _enemy_ended:
		return {kind = "end"}
	if drafting():
		var next := _peek_ai()
		_ai_next = {}
		if next.kind != "end":
			_ai_steps += 1
			var done := _apply_ai(next)
			if not done.is_empty():
				changed.emit()
				return done
	if _enemy_queue.is_empty():
		_enemy_ended = true
		var it := intent()
		if it:
			enemy_acted.emit(it)
		_intent_index += 1
		_end_turn_cleanup("enemy")
		_roll_rival_intent()
		changed.emit()
		return {kind = "end"}
	var a: Dictionary = _enemy_queue.pop_front()
	match a.kind:
		"attack":
			a.amount = pressure_from("enemy", a.base)
			_deal_pressure("player", a.amount)
		"block":
			_gain_composure("enemy", a.amount)
		"status":
			_add_status(a.target, a.status, a.amount)
	changed.emit()
	return a


## Rival turn is over (enemy_step returned "end"): Apis's turn starts (Composure, Spicy, draw).
func start_player_turn() -> void:
	if phase != "enemy":
		return
	phase = "player"
	_start_turn("player")
	changed.emit()


## The whole rival turn at once, for tests/sims (no pacing).
func run_enemy_turn() -> void:
	while phase == "enemy":
		if enemy_step().kind == "end":
			break
	start_player_turn()


# ---------------------------------------------------------------- serve

func _do_serve(recipe: RecipeDef, station: int, side: String) -> Dictionary:
	var k := kitchen(side)
	var target := fighter(_other(side))
	var served: Array[CardInstance] = k.stack(station).duplicate()
	var perfect := recipe != null and RecipeMatch.in_order(recipe, served)
	var showtime := showtime_ready(station, side)
	if side == "enemy":
		held_turns[station] = 0

	k.fighter.heat -= SERVE_COST
	k.served_this_turn = true
	k.last_served_station = station
	k.stack(station).clear()
	var quality := dish_quality(recipe, served, side)
	var target_before := target.confidence + target.composure

	# Effect multiplier: Perfect Order ×1.5, Signature Dish ×2, Burnt ×0.5 (all stack).
	var mult := perfect_mult(side) if perfect else 1.0
	var signature := k.signature_armed
	if signature:
		mult *= 2.0
		k.signature_armed = false
	var burnt := k.fighter.stacks("burnt") > 0
	if burnt:
		mult *= 0.5
		_add_status(side, "burnt", -1)
		_say("Burnt! This Serve is halved.")

	var dish_name := recipe.name if recipe else "Improvised Dish"
	if signature:
		signature_served.emit(side, dish_name)
	dish_revealed.emit(side, recipe, perfect, signature, burnt)
	# Cuisine (GDD §4.11): decided before the effects, so the ticket's chip is what you get.
	var reaction := cuisine_reaction(recipe, side)
	if reaction != "":
		cuisine_reacted.emit(side, recipe, reaction)
		match reaction:
			"weak": _say("%s has never tasted this! +%d Pressure." % [enemy_def.name, weakness_bonus])
			"home": _say("%s: \"Seen it a thousand times.\" −%d Pressure." % [enemy_def.name, specialty_penalty])
			"known": _say("%s came prepared for your %s. −%d Pressure." % [enemy_def.name,
					RecipeDef.cuisine_name(recipe.cuisine), specialty_penalty])

	if recipe:
		_say("SERVE! %s (+%d Quality)%s%s" % [recipe.name, quality,
				" Perfect Order!" if perfect else "", " ×2" if signature else ""])
		# Recipe effect = base value + total Plate Quality (GDD §4.4), on the headline effect.
		var used := _apply_effects(recipe.effects, quality, mult, side, cuisine_pressure(reaction),
				recipe_heal_bonus(side))
		# A dish with no Pressure (Fresh Salad, Risotto) still lands the weakness bonus on its own.
		if reaction == "weak" and not used and not over():
			_deal_pressure(_other(side), weakness_bonus)
		if recipe.cuisine != RecipeDef.HOME and side == "player":
			cuisine_serves[recipe.cuisine] = cuisine_serves.get(recipe.cuisine, 0) + 1
	else:
		_say("Improvised Dish: %d ingredients.%s" % [served.size(), " ×2" if signature else ""])
		_apply_effects([EffectDef.make(EffectDef.Kind.PRESSURE, 2 * served.size())], 0, mult, side)
	# The Signature Dish spends the crowd; otherwise a recipe Serve builds Hype.
	if signature:
		k.hype = 0
	elif recipe:
		_add_hype(recipe.hype, side)
	if reaction == "weak" and not over():
		_hit_weakness(side)
	# Modifiers (GRAND_DESIGN §5.3): Hot Pan hits harder, Crowd Favorite builds Hype.
	if serve_bonus(side) > 0 and not over():
		_deal_pressure(_other(side), pressure_from(side, serve_bonus(side)))
	# Marco's Showtime: a stack he held for turns lands extra Pressure.
	if showtime and not over():
		_say("SHOWTIME! %s's held dish hits +%d." % [enemy_def.name, enemy_def.showtime_bonus])
		gimmick.emit("showtime", enemy_def.showtime_bonus)
		_deal_pressure(_other(side), pressure_from(side, enemy_def.showtime_bonus))
	if mods(side, "crowd_favorite") > 0:
		_add_hype(int(GameDB.modifier("crowd_favorite").amount) * mods(side, "crowd_favorite"), side)
	if perfect and mods(side, "extra_burner") > 0:
		k.burner_next = true

	k.discard.append_array(served)
	var dealt := target_before - (target.confidence + target.composure)
	dish_served.emit(side, recipe, dealt, quality, served.size())
	# Chef's Flow: a Perfect Order Serve fills the meter (after the dish, so its reveal comes first).
	if perfect and not over():
		_gain_flow(side)
	changed.emit()
	return _ok()


# ---------------------------------------------------------------- Combo Stack (GDD §4.3–4.5)

## What serving `side`'s Counter would do right now (plus `extra` laid on its right end, for
## drag previews and the AI). Pure, changes nothing:
## { base, mult, damage (Base × Mult, before statuses), hit (what the rival would lose:
##   statuses, cuisine, Hot Pan), quality, dishes: Array of {recipe, from, to},
##   links: PackedInt32Array (shared card indices), chains, filler: PackedInt32Array,
##   cuisine: flat Pressure from cuisine reactions, heckled, cards }.
func combo_score(side := "player", extra: CardInstance = null) -> Dictionary:
	var extras: Array[CardInstance] = []
	if extra:
		extras.append(extra)
	return combo_score_with(side, extras)


## The best order to play ingredients from hand this turn (recipe hint, GDD §4.5): tries every
## sequence of up to `depth` playable ingredients that fits the Heat (keeping 1 for the Serve when
## the turn has not served yet) and stays below the Overcook cap, and keeps the one that would hit
## hardest when served. { uids: Array[int] in play order, hit: int (after those cards), dishes:
## int, now_hit: int, now_dishes: int }. Empty uids = no sequence adds a dish.
func combo_plan(side := "player", depth := 4) -> Dictionary:
	var k := kitchen(side)
	var now := combo_score(side)
	var out := {uids = [], hit = now.hit, dishes = now.dishes.size(), now_hit = now.hit, now_dishes = now.dishes.size()}
	if not k.combo or phase != side:
		return out
	var pool: Array[CardInstance] = []
	for c in k.hand:
		if c.def.is_ingredient():
			pool.append(c)
	var heat: int = k.fighter.heat - (0 if k.served_this_turn else SERVE_COST)
	var room := mini(COUNTER_SIZE - k.stack(0).size(), overcook_cap - 1 - k.overcook)
	var best := {uids = [], hit = now.hit, dishes = now.dishes.size()}
	_plan_search(side, pool, [], heat, mini(depth, room), best)
	if best.dishes > now.dishes.size():
		out.uids = best.uids
		out.hit = best.hit
		out.dishes = best.dishes
	return out


func _plan_search(side: String, pool: Array[CardInstance], seq: Array[CardInstance], heat: int, left: int,
		best: Dictionary) -> void:
	if not seq.is_empty():
		var sc := combo_score_with(side, seq)
		# More dishes first, then more damage, then fewer cards.
		if sc.dishes.size() > best.dishes or (sc.dishes.size() == best.dishes and sc.hit > best.hit):
			best.dishes = sc.dishes.size()
			best.hit = sc.hit
			best.uids = seq.map(func(c: CardInstance) -> int: return c.uid)
	if left <= 0:
		return
	var seen := {}
	for c in pool:
		if c.def.cost > heat or seq.has(c) or seen.has(c.def.id):
			continue
		seen[c.def.id] = true  # two copies of the same card give the same branch
		var next := seq.duplicate()
		next.append(c)
		_plan_search(side, pool, next, heat - c.def.cost, left - 1, best)


## combo_score with several extra cards appended to the Counter, in order.
func combo_score_with(side: String, extras: Array[CardInstance]) -> Dictionary:
	var k := kitchen(side)
	var st: Array[CardInstance] = k.stack(0).duplicate()
	st.append_array(extras)
	var found := RecipeMatch.find_dishes(k.recipes, st, CHAIN_MULT)
	var quality := RecipeMatch.plate_quality(st)
	if mods(side, "plating_pro") > 0:
		var x := int(GameDB.modifier("plating_pro").amount) - 1
		for i in found.filler:
			quality += st[i].def.quality * x
	var base: int = quality + found.base
	var mult := float(found.add)
	var chains: int = 0 if k.heckled else found.chains
	mult *= pow(CHAIN_MULT, chains)
	if k.signature_armed:
		mult *= 2.0
	if k.fighter.stacks("burnt") > 0:
		mult *= 0.5
	if mods(side, "encore") > 0:
		mult *= pow(1.0 + GameDB.modifier("encore").amount, mods(side, "encore"))
	var damage := roundi(base * mult)
	var flat := 0
	for d: Dictionary in found.dishes:
		flat += cuisine_pressure(cuisine_reaction(d.recipe, side))
	var hit := 0
	if not st.is_empty():
		hit = maxi(0, pressure_from(side, damage) + flat)
		if serve_bonus(side) > 0:
			hit += pressure_from(side, serve_bonus(side))
	return {base = base, mult = mult, damage = damage, hit = hit, quality = quality,
			dishes = found.dishes, links = found.links, chains = chains, filler = found.filler,
			cuisine = flat, heckled = k.heckled, cards = st.size()}


## How a Serve's hit splits over the Counter cards (the per-card attack, GDD §4.5). A card's share = its
## Quality plus its part of each dish base it is in; shares are rounded so they add up exactly.
## { cards: Array[int] (one per Counter card), bonus: int (weakness and flat Serve bonuses) };
## cards + bonus = combo_score().hit. Only for show: the duel still lands one hit.
func hit_shares(side := "player") -> Dictionary:
	var sc := combo_score(side)
	var st: Array = kitchen(side).stack(0)
	var weights := PackedFloat64Array()
	for i in st.size():
		var q: int = st[i].def.quality
		if i in sc.filler and mods(side, "plating_pro") > 0:
			q *= int(GameDB.modifier("plating_pro").amount)
		weights.append(q)
	for d: Dictionary in sc.dishes:
		for i in range(d.from, d.to + 1):
			weights[i] += float(d.recipe.combo_base()) / (d.to - d.from + 1)
	var total := 0.0
	for w in weights:
		total += w
	var pool: int = mini(pressure_from(side, sc.damage), sc.hit) if not st.is_empty() else 0
	var cards: Array[int] = []
	var rest: Array = []
	var left := pool
	for i in weights.size():
		var exact := pool * (weights[i] / total if total > 0.0 else 1.0 / weights.size())
		cards.append(floori(exact))
		left -= cards[i]
		rest.append([exact - cards[i], i])
	# Largest remainders first (ties: the earlier card) take what rounding down left over.
	rest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] + 0.000001 or (absf(a[0] - b[0]) <= 0.000001 and a[1] < b[1]))
	for k in left:
		cards[rest[k % rest.size()][1]] += 1
	return {cards = cards, bonus = sc.hit - pool}


## The dish a Counter Serve is named after: the one with the most steps (ties: the first).
static func headline_dish(dishes: Array) -> RecipeDef:
	var best: RecipeDef = null
	for d: Dictionary in dishes:
		if best == null or d.recipe.requires.size() > best.requires.size():
			best = d.recipe
	return best


func _do_combo_serve(side: String) -> Dictionary:
	var k := kitchen(side)
	var sc := combo_score(side)
	var served: Array[CardInstance] = k.stack(0).duplicate()
	var target := fighter(_other(side))
	var target_before := target.confidence + target.composure
	k.fighter.heat -= SERVE_COST
	k.served_this_turn = true
	k.last_served_station = 0
	k.stack(0).clear()
	k.overcook = 0
	k.heckled = false
	var signature := k.signature_armed
	k.signature_armed = false
	var burnt := k.fighter.stacks("burnt") > 0
	if burnt:
		_add_status(side, "burnt", -1)
		_say("Burnt! This Serve is halved.")
	var dishes: Array = sc.dishes
	var headline := headline_dish(dishes)
	if signature:
		signature_served.emit(side, headline.name if headline else "Combo")
	combo_scored.emit(side, sc)
	dish_revealed.emit(side, headline, headline != null, signature, burnt)
	var names := PackedStringArray()
	for d: Dictionary in dishes:
		names.append(d.recipe.name)
	if names.is_empty():
		_say("SERVE! No dish, just %d ingredients: %d × %.1f" % [served.size(), sc.base, sc.mult])
	else:
		_say("SERVE! %s: %d × %.1f = %d" % [" + ".join(names), sc.base, sc.mult, sc.damage])
	# Cuisine (GDD §4.11): every dish reacts on its own; already summed into sc.cuisine.
	var weak := false
	for d: Dictionary in dishes:
		var r: RecipeDef = d.recipe
		var reaction := cuisine_reaction(r, side)
		if reaction != "":
			cuisine_reacted.emit(side, r, reaction)
			weak = weak or reaction == "weak"
		if r.cuisine != RecipeDef.HOME and side == "player":
			cuisine_serves[r.cuisine] = cuisine_serves.get(r.cuisine, 0) + 1
	# Each dish's other effects fire once, in Counter order; its Pressure number is the dish base.
	for d: Dictionary in dishes:
		var rest: Array[EffectDef] = []
		for e: EffectDef in d.recipe.effects:
			if e.kind != EffectDef.Kind.PRESSURE:
				rest.append(e)
		_apply_effects(rest, 0, 1.0, side, 0, recipe_heal_bonus(side))
	if not over():
		_deal_pressure(_other(side), maxi(0, pressure_from(side, sc.damage) + sc.cuisine))
	if signature:
		k.hype = 0
	else:
		for d: Dictionary in dishes:
			_add_hype(d.recipe.hype, side)
	if weak and not over():
		_hit_weakness(side)
	if serve_bonus(side) > 0 and not over():
		_deal_pressure(_other(side), pressure_from(side, serve_bonus(side)))
	if mods(side, "crowd_favorite") > 0:
		_add_hype(int(GameDB.modifier("crowd_favorite").amount) * mods(side, "crowd_favorite"), side)
	if not dishes.is_empty() and mods(side, "extra_burner") > 0:
		k.burner_next = true
	k.discard.append_array(served)
	var dealt := target_before - (target.confidence + target.composure)
	dish_served.emit(side, headline, dealt, sc.quality, served.size())
	# Chef's Flow: +1 per dish, at most one pick per Serve.
	for _d in dishes:
		if over() or _gain_flow(side):
			break
	changed.emit()
	return _ok()


func _add_overcook(side: String, amount: int) -> void:
	var k := kitchen(side)
	var was := k.overcook
	k.overcook += amount
	if was < overcook_cap and k.overcook >= overcook_cap and not k.stack(0).is_empty():
		_say("The Counter is ON FIRE! Serve or Clear it, or it burns.")
		counter_on_fire.emit(side)


## End Turn while On Fire: the Counter burns (no damage) and the chef loses burn_penalty.
func _burn_counter(side: String) -> void:
	var k := kitchen(side)
	var n := k.stack(0).size()
	k.discard.append_array(k.stack(0))
	k.stack(0).clear()
	k.overcook = 0
	_say("The Counter burns! %d cards lost." % n)
	counter_burned.emit(side, n, burn_penalty)
	_lose_confidence(side, burn_penalty, "burn")


## End of a drafting rival's turn: maybe telegraph a disruption for its next one (GDD §4.9).
## Its own RNG stream, so it never shifts a shuffle or an AI choice.
func _roll_rival_intent() -> void:
	rival_intent = ""
	if not combo("player") or not drafting() or over():
		return
	var greedy: bool = kitchen("player").stack(0).size() >= intent_greedy_at
	if _intent_rng.next() >= (intent_greedy_chance if greedy else intent_chance):
		return
	rival_intent = INTENTS[_intent_rng.index(INTENTS.size())]
	_say("%s is planning a %s!" % [enemy_def.name, rival_intent.capitalize()])
	intent_telegraphed.emit(rival_intent)


func _apply_rival_intent() -> void:
	var kind := rival_intent
	rival_intent = ""
	if kind == "":
		return
	var k := kitchen("player")
	var amount := 0
	match kind:
		"knock":
			amount = mini(knock_cards, k.stack(0).size())
			for _i in amount:
				k.discard.append(k.stack(0).pop_back())
			_say("%s knocks %d cards off your Counter!" % [enemy_def.name, amount] if amount > 0 else "Knock missed.")
		"splash":
			if not k.stack(0).is_empty():
				amount = splash_overcook
				_say("%s splashes your Counter: +%d Overcook!" % [enemy_def.name, amount])
				_add_overcook("player", amount)
			else:
				_say("Splash missed.")
		"heckle":
			amount = 1
			k.heckled = true
			_say("%s heckles you: no Chain on your next Serve." % enemy_def.name)
	disruption.emit(kind, amount)


## After a weakness Serve: the crowd loves it, the rival is Stumped (never stacks), and a rival
## that studies weaknesses may now have learned it.
func _hit_weakness(side: String) -> void:
	var rival := _other(side)
	_add_hype(weakness_hype, side)
	if fighter(rival).stacks("stumped") == 0 and stumped_heat > 0:
		_add_status(rival, "stumped", stumped_heat)
	weakness_hits += 1
	var n := enemy_def.studies_weakness_after
	if n > 0 and weakness_hits >= n and not _studied:
		var was := rival_weakness()
		_studied = true
		_say("%s has studied your %s. It won't work again." % [enemy_def.name, RecipeDef.cuisine_name(was)])
		weakness_shifted.emit("studied", "")


## Does this rival have a second phase (Bruno)?
func has_phase2() -> bool:
	return enemy_def.weakness_phase2 != RecipeDef.HOME or enemy_def.phase2_heat > 0 or enemy_def.phase2_focus > 0


func in_phase2() -> bool:
	return _phase2


## Marco's Showtime (LEVEL_DESIGN.md §3.1): this rival Station's stack has been held long
## enough that Serving it lands the bonus. Public: the HUD makes the stack glow.
func showtime_ready(station: int, side := "enemy") -> bool:
	return side == "enemy" and enemy_def.showtime_held > 0 and station >= 0 and station < STATIONS \
			and not kitchen("enemy").stack(station).is_empty() and held_turns[station] >= enemy_def.showtime_held


## Rival turns until Bruno's next Grill flare (1 = his next turn), or 0 when there is none to come.
func flare_in() -> int:
	if enemy_def.flare_every <= 0 or _phase2:
		return 0
	return enemy_def.flare_every - rival_turns % enemy_def.flare_every


## Start of every rival turn (after Spicy and Heat): the rival's own gimmicks.
func _rival_turn_gimmicks() -> void:
	rival_turns += 1
	var k := kitchen("enemy")
	for s in STATIONS:
		held_turns[s] = held_turns[s] + 1 if not k.stack(s).is_empty() else 0
	# The Counter is built to be long, so it has its own (higher) limit.
	var n := enemy_def.crowded_counter if combo("player") else enemy_def.crowded_station
	if n > 0 and kitchen("player").stations.any(func(st: Array) -> bool: return st.size() >= n):
		_say("%s frowns at your crowded %s. Rattled!" % [enemy_def.name, "Counter" if combo("player") else "Station"])
		_add_status("player", "rattled", enemy_def.crowded_rattled)
		gimmick.emit("crowded", enemy_def.crowded_rattled)
	if enemy_def.flare_every > 0 and not _phase2 and rival_turns % enemy_def.flare_every == 0 \
			and player.stacks("burnt") == 0:
		_say("Grill flare! %s scorches your next dish." % enemy_def.name)
		_add_status("player", "burnt", 1)
		gimmick.emit("flare", 1)
	if _phase2 and enemy_def.phase2_focus > 0:
		_add_status("enemy", "focus", enemy_def.phase2_focus)


## Bruno (GDD §4.11): below phase2_at of their Confidence the weakness switches.
func _check_phase2() -> void:
	if _phase2 or not has_phase2():
		return
	if enemy.confidence > enemy.max_confidence * enemy_def.phase2_at or enemy.confidence <= 0:
		return
	_phase2 = true
	var w := rival_weakness()
	if w != "":
		_say("%s changes tactics! Now weak to %s." % [enemy_def.name, RecipeDef.cuisine_name(w)])
	weakness_shifted.emit("phase2", w)
	gimmick.emit("phase2", enemy_def.phase2_heat)


# ---------------------------------------------------------------- turn flow (rules)

## Start of a side's turn (GDD §4.2 step 1): Composure → 0, Spicy ticks, Heat refills, draw.
func _start_turn(side: String) -> void:
	var k := kitchen(side)
	if side == "player":
		turn += 1
	k.fighter.composure = 0
	k.served_this_turn = false
	k.moved_this_turn = false
	k.extra_moves = 0
	_tick_spicy(side)
	if over():
		return
	# Food left on the Counter keeps cooking (GDD §4.4).
	if k.combo and not k.stack(0).is_empty():
		_add_overcook(side, hold_overcook)
	k.fighter.heat =k.max_heat + (enemy_def.phase2_heat if side == "enemy" and _phase2 else 0)
	if side == "enemy":
		_rival_turn_gimmicks()
		if over():
			return
	var stumped := k.fighter.stacks("stumped")
	if stumped > 0:
		k.fighter.heat = maxi(0, k.fighter.heat - stumped)
		_add_status(side, "stumped", -stumped)
		_say("%s is still Stumped: −%d Heat." % [chef_name(side), stumped])
	if k.burner_next:
		k.burner_next = false
		k.fighter.heat += int(GameDB.modifier("extra_burner").amount)
	var inspired := k.fighter.stacks("inspired")
	if inspired > 0:
		_add_status(side, "inspired", -inspired)
	_draw(k.hand_size + inspired + mods(side, "prep_cook"), side)
	k.mise_used = false
	_mise_en_place(side)
	if side == "player":
		turn_started.emit(turn)


## End of a side's turn (GDD §4.2 step 4): hand discarded except Retain cards, stations stay,
## Flustered and Rattled count down.
func _end_turn_cleanup(side: String) -> void:
	var k := kitchen(side)
	var kept: Array[CardInstance] = []
	for c in k.hand:
		(kept if c.def.retain else k.discard).append(c)
	k.hand = kept
	for id in ["flustered", "rattled"]:
		if k.fighter.stacks(id) > 0:
			_add_status(side, id, -1)


## Spicy: lose X Confidence (ignores Composure), then X − 1.
func _tick_spicy(side: String) -> void:
	var x := fighter(side).stacks("spicy")
	if x <= 0:
		return
	_say("%s feels the burn: −%d" % [chef_name(side), x])
	_lose_confidence(side, x, "spicy")
	_add_status(side, "spicy", -1)


# ---------------------------------------------------------------- effects

## Effects of a card or dish played by `side`. `bonus` is added to the first effect's amount
## (recipe Quality); `mult` scales it all. `pressure_delta` (cuisine, GDD §4.11) is added flat to
## the first Pressure effect after statuses and multipliers. Returns true when it was used.
## `heal_bonus` (Family Recipe) is added flat to every Restore effect, after the multipliers.
func _apply_effects(effects: Array[EffectDef], bonus: int, mult: float, side: String, pressure_delta := 0,
		heal_bonus := 0) -> bool:
	var used := false
	for i in effects.size():
		if over():
			return used
		var e := effects[i]
		var scaled := floori((e.amount + (bonus if i == 0 else 0)) * mult)
		match e.kind:
			EffectDef.Kind.PRESSURE:
				var hit := pressure_from(side, scaled)
				if not used and pressure_delta != 0:
					hit = maxi(0, hit + pressure_delta)
					used = true
				_deal_pressure(_other(side), hit)
			EffectDef.Kind.COMPOSURE:
				_gain_composure(side, scaled)
			EffectDef.Kind.HEAL:
				if heal_bonus > 0:
					_say("Family Recipe: +%d Confidence." % heal_bonus)
				_heal(scaled + heal_bonus, side)
			EffectDef.Kind.DRAW:
				_draw(e.amount, side)
			EffectDef.Kind.HYPE:
				_add_hype(e.amount, side)
			EffectDef.Kind.STATUS:
				var to := side if e.target == EffectDef.Target.SELF else _other(side)
				_add_status(to, e.status, maxi(1, scaled))
			EffectDef.Kind.CLEANSE:
				_cleanse(e.amount, side)
	return used


## Pressure hits Composure first, then Confidence. `amount` already includes statuses.
func _deal_pressure(target: String, amount: int) -> void:
	var f := fighter(target)
	var blocked := mini(f.composure, amount)
	f.composure -= blocked
	pressure_dealt.emit(target, amount, blocked)
	_lose_confidence(target, amount - blocked, "pressure")


func _lose_confidence(target: String, amount: int, source: String) -> void:
	var f := fighter(target)
	if amount > 0:
		confidence_lost.emit(target, mini(amount, f.confidence), source)
	f.confidence = maxi(0, f.confidence - amount)
	if f.confidence == 0 and not over():
		phase = "won" if target == "enemy" else "lost"
		_say("%s gives up!" % enemy_def.name if target == "enemy" else "Apis loses heart...")
		duel_ended.emit(_other(target))
	elif target == "enemy" and amount > 0:
		_check_phase2()


func _add_status(side: String, id: String, delta: int) -> void:
	if id == "spicy" and side == "player" and delta > 0:
		delta = maxi(1, roundi(delta * rival_scale()))
	var s := fighter(side).statuses
	var v: int = s.get(id, 0) + delta
	if v > 0:
		s[id] = v
	else:
		s.erase(id)
	if delta > 0:
		status_applied.emit(side, id, delta)


func _cleanse(count: int, side: String) -> void:
	var f := fighter(side)
	for _n in count:
		var found := ""
		for id in StatusDefs.CLEANSE_ORDER:
			if f.stacks(id) > 0:
				found = id
				break
		if found == "":
			return
		f.statuses.erase(found)
		_say("Cleansed %s." % found)


func _gain_composure(target: String, amount: int) -> void:
	if target == "enemy" and amount > 0:
		amount = maxi(1, roundi(amount * rival_scale() * enemy_def.composure_scale))
	fighter(target).composure += amount
	composure_gained.emit(target, amount)


func _heal(amount: int, side: String) -> void:
	var f := fighter(side)
	f.confidence = mini(f.max_confidence, f.confidence + amount)


func _add_hype(amount: int, side: String) -> void:
	var k := kitchen(side)
	k.hype = mini(MAX_HYPE, k.hype + amount)
	# The Signature Dish is the MC's move (GDD §4.5): a rival's full crowd brings no card.
	if side == "player" and k.hype >= MAX_HYPE and not k.signature_given:
		k.signature_given = true
		k.hand.append(_instance(SIGNATURE_CARD))
		_say("The crowd goes wild! Signature Dish unlocked!")
		signature_ready.emit(side)


func _draw(n: int, side: String) -> void:
	var k := kitchen(side)
	var drawn := 0
	for _i in n:
		if k.draw_pile.is_empty():
			if k.discard.is_empty():
				break
			k.draw_pile = k.discard
			k.discard = []
			_shuffle(k)
		k.hand.append(k.draw_pile.pop_back())
		drawn += 1
	if drawn > 0:
		cards_drawn.emit(side, drawn)


## Fisher–Yates, then reshuffle a Technique clump on top (the draw end) a few times before
## accepting it. Light pseudo-random: it removes the worst streaks, not the luck.
func _shuffle(k: Kitchen) -> void:
	for _try in CLUMP_RETRIES + 1:
		k.rng.shuffle(k.draw_pile)
		if not _clumped(k.draw_pile):
			return


static func _clumped(pile: Array[CardInstance]) -> bool:
	var n := 0
	for i in mini(CLUMP_WINDOW, pile.size()):
		if not pile[pile.size() - 1 - i].def.is_ingredient():
			n += 1
	return n >= CLUMP_TECHNIQUES


## Bad-luck protection after the start-of-turn draw: a hand with no ingredient that can be
## placed swaps one Technique for the top ingredient of the draw pile. Once per turn, for both
## sides, and announced, so it is never hidden help.
func _mise_en_place(side: String) -> void:
	var k := kitchen(side)
	if k.mise_used:
		return
	# Mise Master: also when the hand holds just 1 placeable ingredient.
	var allowed := 1 if mods(side, "mise_master") > 0 else 0
	var placeable := 0
	var technique: CardInstance = null
	for c in k.hand:
		if c.def.is_ingredient() and _placeable(c, k):
			placeable += 1
			if placeable > allowed:
				return
		if technique == null and not c.def.is_ingredient() and c.def.special != "signature":
			technique = c
	if technique == null:
		return
	for i in range(k.draw_pile.size() - 1, -1, -1):
		var c := k.draw_pile[i]
		if c.def.is_ingredient() and _placeable(c, k):
			k.draw_pile[i] = technique
			k.hand[k.hand.find(technique)] = c
			k.mise_used = true
			_say("Mise en place! %s preps %s." % [chef_name(side), c.def.name])
			mise_en_place.emit(side, c, technique)
			return


## An ingredient this kitchen could put down this turn (affordable, a station has room).
static func _placeable(c: CardInstance, k: Kitchen) -> bool:
	if c.def.cost > k.fighter.heat:
		return false
	for s in k.stations.size():
		if k.stack(s).size() < k.station_size:
			return true
	return false


# ---------------------------------------------------------------- helpers

## The drafting rival's next action, decided once and kept until it is played.
func _peek_ai() -> Dictionary:
	if _ai_next.is_empty():
		_ai_next = {kind = "end"} if _ai_steps >= RivalAI.MAX_STEPS else RivalAI.choose(self)
	return _ai_next


## Plays a RivalAI action with the normal rules. Returns the step for the visuals, or {} when
## the action was refused (then the rival ends its turn instead of looping).
func _apply_ai(a: Dictionary) -> Dictionary:
	var k := kitchen("enemy")
	match a.kind:
		"place", "technique":
			var i := k.hand_index(a.uid)
			if i < 0:
				return {}
			var card := k.hand[i]
			var station: int = a.get("station", -1)
			if not play(a.uid, station, "enemy").ok:
				return {}
			return {kind = a.kind, station = station, card = card}
		"serve":
			var recipe := RecipeMatch.best_dish(k.recipes, k.stack(a.station))
			var perfect := recipe != null and RecipeMatch.in_order(recipe, k.stack(a.station))
			k.gained = null
			if not serve(a.station, "enemy").ok:
				return {}
			var step := {kind = "serve", station = a.station, recipe = recipe, perfect = perfect}
			# Chef's Flow modifier the rival took with this Serve (the Turn Director announces it).
			if k.gained:
				step.modifier = k.gained
				k.gained = null
			return step
	return {}


func _fill_deck(side: String, deck: Array[CardDef]) -> void:
	var k := kitchen(side)
	for def in deck:
		k.draw_pile.append(_instance(def))
	_shuffle(k)


func _instance(def: CardDef) -> CardInstance:
	var c := CardInstance.new(_next_uid, def)
	_next_uid += 1
	return c


func _say(line: String) -> void:
	log_lines.append(line)
	if log_lines.size() > 30:
		log_lines.remove_at(0)


static func _other(side: String) -> String:
	return "enemy" if side == "player" else "player"


static func _ok() -> Dictionary:
	return {ok = true, reason = ""}


static func _fail(reason: String) -> Dictionary:
	return {ok = false, reason = reason}


func _not_your_turn() -> Dictionary:
	return _fail("The duel is over." if over() else "Wait for your turn.")


static func _make_signature_card() -> CardDef:
	var c := CardDef.new()
	c.id = "signature"
	c.name = "Signature Dish"
	c.type = CardDef.Type.TECHNIQUE
	c.cost = 0
	c.text = "Your next Serve has ×2 effect. Retain. Once per duel."
	c.retain = true
	c.exhaust = true
	c.special = "signature"
	return c


# ---------------------------------------------------------------- Chef's Flow (GRAND_DESIGN §5)

## Stacks of a modifier on `side` (0 = not owned).
func mods(side: String, id: String) -> int:
	return kitchen(side).mod(id)


## The Perfect Order multiplier for `side` (Encore raises it).
func perfect_mult(side: String) -> float:
	var enc := GameDB.modifier("encore")
	return PERFECT_ORDER_MULT + enc.amount * mods(side, "encore")


## Quality a dish gets from `plate` (Plating Pro multiplies the Garnish part).
func dish_quality(recipe: RecipeDef, plate: Array[CardInstance], side: String) -> int:
	var q := RecipeMatch.plate_quality(plate)
	if recipe and mods(side, "plating_pro") > 0:
		var extra := int(GameDB.modifier("plating_pro").amount) - 1
		for i in range(recipe.requires.size(), plate.size()):
			q += plate[i].def.quality * extra
	return q


## Flat Pressure a Serve adds on top of the dish (Hot Pan).
func serve_bonus(side: String) -> int:
	return int(GameDB.modifier("hot_pan").amount) * mods(side, "hot_pan")


## True when `side` holds this Kitchen Tool (only Apis ever does).
func has_tool(id: String, side := "player") -> bool:
	return side == "player" and tools.has(id)


## Family Recipe (LEVEL_DESIGN.md §5): extra Confidence each Restore effect of a recipe gives.
func recipe_heal_bonus(side := "player") -> int:
	if not has_tool("family_recipe", side):
		return 0
	var t := GameDB.tool("family_recipe")
	return int(t.amount) if t else 0


## Second Wind (LEVEL_DESIGN.md §5): Confidence restored after this duel is won. RunState adds it.
func win_heal(side := "player") -> int:
	var m := GameDB.modifier("second_wind")
	return int(m.amount) * mods(side, "second_wind") if m else 0


## The player picks one of the offered modifiers (the pick-1-of-3 overlay).
func pick_modifier(id: String, side := "player") -> Dictionary:
	var k := kitchen(side)
	for m in k.offer:
		if m.id == id:
			_take_modifier(side, m)
			changed.emit()
			return _ok()
	return _fail("That modifier is not on offer.")


## Returns true when the meter filled and an offer was made.
func _gain_flow(side: String) -> bool:
	var k := kitchen(side)
	k.flow += 1
	if k.flow < k.flow_threshold():
		return false
	k.flow = 0
	k.flow_level += 1
	var choices := _make_offer(side)
	if choices.is_empty():
		return false
	_say("Chef's Flow! %s is on a roll." % chef_name(side))
	if side == "player":
		k.offer = choices
		flow_offer.emit(side, choices)
	else:
		flow_offer.emit(side, choices)
		_take_modifier(side, RivalAI.pick_modifier(self, choices, side))
	return true


func _take_modifier(side: String, m: ModifierDef) -> void:
	var k := kitchen(side)
	k.offer = []
	k.modifiers[m.id] = k.mod(m.id) + 1
	k.gained = m
	_say("%s takes %s." % [chef_name(side), m.name])
	modifier_gained.emit(side, m, k.mod(m.id))


## 2 Commons + 1 slot (Rare 25%, or for sure after RARE_PITY offers without one), never a
## non-stackable modifier already owned, and one that fits the deck's build when there is one.
func _make_offer(side: String) -> Array[ModifierDef]:
	var k := kitchen(side)
	var build := build_tags(side)
	var commons: Array[ModifierDef] = []
	var rares: Array[ModifierDef] = []
	for m in GameDB.modifiers():
		if not m.stackable and k.mod(m.id) > 0:
			continue
		if m.run_only and side == "enemy":
			continue
		# Nothing to move on the Counter (GDD §4.7).
		if m.id == "free_move" and k.combo:
			continue
		if side == "player" and player_no_offer.has(m.id):
			continue
		# Never offer a modifier made for a tag this deck does not use.
		if m.tag != "" and not build.has(m.tag):
			continue
		(rares if m.is_rare() else commons).append(m)
	var out: Array[ModifierDef] = []
	for _i in 2:
		_take_random(commons, out, k.offer_rng)
	var rare := k.offers_without_rare >= RARE_PITY or k.offer_rng.next() < RARE_CHANCE
	if rare and not rares.is_empty():
		_take_random(rares, out, k.offer_rng)
	else:
		_take_random(commons, out, k.offer_rng)
	# Pool running dry: fill from whatever is left.
	while out.size() < 3 and not (commons.is_empty() and rares.is_empty()):
		_take_random(commons if not commons.is_empty() else rares, out, k.offer_rng)
	# Build match: a modifier made for a tag the deck leans on takes the first Common slot.
	if not out.any(func(m: ModifierDef) -> bool: return m.tag != ""):
		var pool := commons.filter(func(m: ModifierDef) -> bool: return m.tag != "")
		if not pool.is_empty() and not out.is_empty():
			out[0] = pool[k.offer_rng.index(pool.size())]
	var has_rare := out.any(func(m: ModifierDef) -> bool: return m.is_rare())
	k.offers_without_rare = 0 if has_rare else k.offers_without_rare + 1
	return out


static func _take_random(from: Array[ModifierDef], into: Array[ModifierDef], rng: SeededRng) -> void:
	if from.is_empty():
		return
	into.append(from.pop_at(rng.index(from.size())))


## Ingredient tags with 3+ cards in this side's deck (its "build").
func build_tags(side: String) -> Dictionary:
	var k := kitchen(side)
	var count := {}
	var piles: Array = [k.draw_pile, k.hand, k.discard, k.exhausted]
	piles.append_array(k.stations)
	for pile: Array in piles:
		for c: CardInstance in pile:
			if c.def.is_ingredient():
				for t in c.def.tags:
					count[t] = count.get(t, 0) + 1
	var out := {}
	for t in count:
		if count[t] >= 3:
			out[t] = true
	return out


func _move_left(k: Kitchen) -> bool:
	if not k.moved_this_turn:
		return true
	var fm := k.mod("free_move")
	return fm > 0 and 1 + k.extra_moves < int(GameDB.modifier("free_move").amount)


func _use_move(k: Kitchen) -> void:
	if k.moved_this_turn:
		k.extra_moves += 1
	k.moved_this_turn = true


## Put one deck card per id on top of Apis's draw pile (drawn first, in this order), so the
## Day 1 tutorial opens with a dish in hand (SeasonDirector.tutorial_opening).
func _stack_opening(ids: PackedStringArray) -> void:
	var pile := kitchen("player").draw_pile
	for i in range(ids.size() - 1, -1, -1):
		for j in pile.size():
			if pile[j].def.id == ids[i]:
				var c := pile[j]
				pile.remove_at(j)
				pile.push_back(c)
				break
