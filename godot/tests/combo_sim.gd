extends SceneTree
## Combo Stack scoring prototype (COMBO_STACK.md §1.3–§1.4). Pure logic, no Duel, no UI.
## 1. Checks the worked example numbers.  2. Plays many solo turns with simple policies and
## prints damage per turn, Serves, burns and turns needed to reach each rival HP target.
## Run:  godot --headless --path godot --script res://tests/combo_sim.gd

# Tunables (COMBO_STACK *(guess)* numbers).
const OVERCOOK_CAP := 12
const HOLD_OVERCOOK := 2
const HAND := 5
const HEAT := 3
const SERVE_COST := 1
const CHAIN_MULT := 1.5
const MAX_TURNS := 12
const RUNS := 2000
## How much the policy values an unfinished recipe at the end of the Counter (per card).
const PLAN_WEIGHT := 6
const HP_TARGETS := [300, 500, 800, 1000, 1500, 2000]

var failures := 0
var uid_seq := 1
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 7
	_worked_example()
	_overlap_rules()
	_balance()
	print("combo_sim: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)


# ---------------------------------------------------------------- scoring

static func dish_base(r: RecipeDef) -> int:
	for e in r.effects:
		if e.kind == EffectDef.Kind.PRESSURE:
			return e.amount
	return 0


static func dish_mult(r: RecipeDef) -> int:
	return r.requires.size() - 1


## Every contiguous window that matches a recipe in exact order: { recipe, from, to } (inclusive).
static func windows(known: Array[RecipeDef], stack: Array[CardInstance]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in known:
		var n := r.requires.size()
		for s in stack.size() - n + 1:
			var ok := true
			for i in n:
				if not RecipeMatch.fits(r.requires[i], stack[s + i]):
					ok = false
					break
			if ok:
				out.append({recipe = r, from = s, to = s + n - 1})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.from < b.from)
	return out


## Best set of dishes (each next dish starts at or after the previous one's last card, so at
## most one shared card = Link). Returns { base, mult, damage, dishes, links, chains, quality }.
static func score(known: Array[RecipeDef], stack: Array[CardInstance]) -> Dictionary:
	var quality := RecipeMatch.plate_quality(stack)
	var best := _eval(quality, [])
	var wins := windows(known, stack)
	var state := {best = best}
	_pick(wins, 0, -1, [], quality, state)
	return state.best


static func _pick(wins: Array[Dictionary], i: int, last_to: int, chosen: Array,
		quality: int, state: Dictionary) -> void:
	if i == wins.size():
		var s := _eval(quality, chosen)
		if s.damage > state.best.damage:
			state.best = s
		return
	var w: Dictionary = wins[i]
	if w.from >= last_to:
		chosen.append(w)
		_pick(wins, i + 1, w.to, chosen, quality, state)
		chosen.pop_back()
	_pick(wins, i + 1, last_to, chosen, quality, state)


static func _eval(quality: int, chosen: Array) -> Dictionary:
	var base := quality
	var add := 1
	var links := 0
	var chains := 0
	for k in chosen.size():
		var d: Dictionary = chosen[k]
		base += dish_base(d.recipe)
		add += dish_mult(d.recipe)
		if k > 0:
			var p: Dictionary = chosen[k - 1]
			if d.from == p.to:
				links += 1
			var touching: bool = d.from <= p.to + 1
			if touching and d.recipe.cuisine == p.recipe.cuisine and d.recipe.cuisine != "HOME":
				chains += 1
	add += links
	var mult := float(add) * pow(CHAIN_MULT, chains)
	return {base = base, mult = mult, damage = roundi(base * mult), dishes = chosen.duplicate(),
		links = links, chains = chains, quality = quality}


## Length of the longest tail of the stack that is the start of some recipe (a dish in progress).
static func open_tail(known: Array[RecipeDef], stack: Array[CardInstance]) -> int:
	var best := 0
	for k in range(1, stack.size() + 1):
		var tail := stack.slice(stack.size() - k)
		for r in known:
			if k < r.requires.size() and RecipeMatch.is_prefix(r, tail):
				best = max(best, k)
	return best


# ---------------------------------------------------------------- checks

func _cards(ids: Array) -> Array[CardInstance]:
	var out: Array[CardInstance] = []
	for id in ids:
		uid_seq += 1
		out.append(CardInstance.new(uid_seq, GameDB.card(id)))
	return out


func _check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL: " + what)


func _worked_example() -> void:
	var basics := GameDB.book_recipes(["basics"])
	var s := score(basics, _cards(["bread", "beef", "tomato", "bread", "butter", "egg", "onion"]))
	var names: Array = s.dishes.map(func(d: Dictionary) -> String: return d.recipe.id)
	print("worked example: %s  base %d x mult %.1f = %d  (links %d, chains %d)" % [
		names, s.base, s.mult, s.damage, s.links, s.chains])
	_check(names == ["sandwich", "toast", "omelette"], "worked example dishes")
	_check(s.base == 36 and s.damage == 486, "worked example 36 x 9 x 1.5 (Toast + Omelette chain) = 486")
	var alone := score(basics, _cards(["bread", "beef", "tomato", "bread"]))
	print("sandwich alone: base %d x mult %.1f = %d" % [alone.base, alone.mult, alone.damage])
	_check(alone.damage == 68, "sandwich alone = 68")


func _overlap_rules() -> void:
	var all := GameDB.book_recipes(GameDB.ALL_BOOKS)
	# Wrong order is filler only.
	var junk := score(all, _cards(["tomato", "bread", "beef"]))
	_check(junk.dishes.is_empty() and junk.damage == junk.quality, "wrong order = filler")
	# Two dishes sharing two cards may not both count.
	var s := score(all, _cards(["butter", "beef", "chili"]))  # Classic Steak 1-3, Skewers 2-3
	_check(s.dishes.size() == 1, "max one shared card")
	# Chain: two GRILL dishes touching (Skewers then Steak).
	var c := score(all, _cards(["beef", "chili", "butter", "beef", "chili"]))
	print("chain test: %d dishes, chains %d, %d x %.2f = %d" % [c.dishes.size(), c.chains,
		c.base, c.mult, c.damage])
	_check(c.chains == 1, "same-cuisine touching dishes chain")


# ---------------------------------------------------------------- balance sim

## policy: serve when the Counter has >= `length` cards, or when holding would burn it.
func _play(deck_ids: Array, known: Array[RecipeDef], length: int) -> Dictionary:
	var draw: Array[CardInstance] = _cards(deck_ids)
	draw.shuffle()
	var discard: Array[CardInstance] = []
	var counter: Array[CardInstance] = []
	var overcook := 0
	var total := 0
	var per_turn: Array[int] = []
	var serves := 0
	var burns := 0
	var serve_sizes := 0
	var dish_count := 0
	for turn in MAX_TURNS:
		if not counter.is_empty():
			overcook += HOLD_OVERCOOK
		var hand: Array[CardInstance] = []
		for i in HAND:
			if draw.is_empty():
				draw = discard
				discard = []
				draw.shuffle()
			if draw.is_empty():
				break
			hand.append(draw.pop_back())
		var heat := HEAT
		var dealt := 0
		var cap_left := func() -> bool: return overcook < OVERCOOK_CAP - 1
		# Place cards: best preview damage first, keep 1 Heat for the Serve.
		while true:
			if counter.size() >= length or not cap_left.call():
				break
			var best_i := -1
			var best_dmg := -1
			for i in hand.size():
				var c := hand[i]
				if c.def.type != 0 or c.def.cost > heat - SERVE_COST:
					continue
				var trial := counter.duplicate()
				trial.append(c)
				var d: int = score(known, trial).damage + PLAN_WEIGHT * open_tail(known, trial) + rng.randi_range(0, 2)
				if d > best_dmg:
					best_dmg = d
					best_i = i
			if best_i < 0:
				break
			var card := hand[best_i]
			hand.remove_at(best_i)
			heat -= card.def.cost
			counter.append(card)
			overcook += 1
		# Serve when long enough, or when the next turn's hold would set it On Fire.
		var would_burn := overcook + HOLD_OVERCOOK >= OVERCOOK_CAP
		if not counter.is_empty() and heat >= SERVE_COST and (counter.size() >= length or would_burn):
			var s := score(known, counter)
			dealt = s.damage
			serves += 1
			serve_sizes += counter.size()
			dish_count += s.dishes.size()
			discard.append_array(counter)
			counter.clear()
			overcook = 0
		elif overcook >= OVERCOOK_CAP:
			burns += 1
			discard.append_array(counter)
			counter.clear()
			overcook = 0
		total += dealt
		per_turn.append(total)
		discard.append_array(hand)
	return {per_turn = per_turn, serves = serves, burns = burns, serve_sizes = serve_sizes, dishes = dish_count}


func _balance() -> void:
	var starter := ["egg", "egg", "bread", "bread", "tomato", "tomato", "butter", "butter",
		"quickChop", "deepBreath"]
	var midrun := starter + ["beef", "beef", "onion", "onion", "bread", "cheese", "chili", "chicken",
		"rice", "soySauce"]
	var decks := [
		{name = "starter / basics", ids = starter, known = GameDB.book_recipes(["basics"])},
		{name = "mid-run / all books", ids = midrun, known = GameDB.book_recipes(GameDB.ALL_BOOKS)},
	]
	for deck in decks:
		print("\n== %s (%d runs x %d turns) ==" % [deck.name, RUNS, MAX_TURNS])
		var header := "serve at | dmg/turn | dmg/serve | cards/serve | dishes/serve"
		for hp in HP_TARGETS:
			header += " | %d HP" % hp
		print(header)
		for length in [2, 3, 4, 5, 6, 7, 8, 10]:
			var sum_total := 0.0
			var serves := 0
			var burns := 0
			var sizes := 0
			var dishes := 0
			var reach := {}
			for hp in HP_TARGETS:
				reach[hp] = []
			for run in RUNS:
				var r := _play(deck.ids, deck.known, length)
				sum_total += r.per_turn[-1]
				serves += r.serves
				burns += r.burns
				sizes += r.serve_sizes
				dishes += r.dishes
				for hp in HP_TARGETS:
					var t := MAX_TURNS + 1
					for i in r.per_turn.size():
						if r.per_turn[i] >= hp:
							t = i + 1
							break
					reach[hp].append(t)
			var line := "%8d | %8.1f | %9.1f | %11.1f | %12.2f" % [length,
				sum_total / RUNS / MAX_TURNS, sum_total / max(serves, 1), float(sizes) / max(serves, 1),
				float(dishes) / max(serves, 1)]
			for hp in HP_TARGETS:
				var arr: Array = reach[hp]
				arr.sort()
				var med: int = arr[arr.size() / 2]
				line += " | %s" % (str(med) if med <= MAX_TURNS else ">%d" % MAX_TURNS)
			print(line)
