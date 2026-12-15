class_name RecipeMatch
## Recipe matching against the Plate / Prep Board. Pure functions.


static func fits(req: String, card: CardInstance) -> bool:
	if req.begins_with("card:"):
		return card.def.id == req.substr(5)
	return card.def.tags.has(req)


## How many requirements are left unmet when each Plate ingredient may fill at most one slot.
## Sizes are tiny (≤6 slots, ≤6 ingredients), so plain backtracking is fine and handles
## multi-tag ingredients and duplicates like VEGGIE + VEGGIE correctly.
static func missing_count(recipe: RecipeDef, plate: Array[CardInstance]) -> int:
	var used: Array[bool] = []
	used.resize(plate.size())
	used.fill(false)
	var state := {best = recipe.requires.size()}
	_search(recipe.requires, plate, used, 0, 0, state)
	return state.best


static func _search(reqs: PackedStringArray, plate: Array[CardInstance], used: Array[bool],
		i: int, missing: int, state: Dictionary) -> void:
	if missing >= state.best:
		return
	if i == reqs.size():
		state.best = missing
		return
	for p in plate.size():
		if not used[p] and fits(reqs[i], plate[p]):
			used[p] = true
			_search(reqs, plate, used, i + 1, missing, state)
			used[p] = false
			if state.best == 0:
				return
	_search(reqs, plate, used, i + 1, missing + 1, state)


## { ready: Array[RecipeDef] (servable now), almost: Array[RecipeDef] (one slot short) }
static func check(known: Array[RecipeDef], plate: Array[CardInstance]) -> Dictionary:
	var ready: Array[RecipeDef] = []
	var almost: Array[RecipeDef] = []
	for r in known:
		var m := missing_count(r, plate)
		if m == 0:
			ready.append(r)
		elif m == 1:
			almost.append(r)
	return {ready = ready, almost = almost}


static func plate_quality(plate: Array[CardInstance]) -> int:
	var sum := 0
	for c in plate:
		sum += c.def.quality
	return sum


## Perfect Order (ART_DIRECTION §6.2): the stack starts with the recipe's steps exactly, in
## Recipe Book order. Anything placed after the last step is Garnish and does not break it.
static func in_order(recipe: RecipeDef, plate: Array[CardInstance]) -> bool:
	var n := recipe.requires.size()
	if plate.size() < n:
		return false
	for i in n:
		if not fits(recipe.requires[i], plate[i]):
			return false
	return true


## True when the whole stack is the start of the recipe's step list (still on the path).
static func is_prefix(recipe: RecipeDef, stack: Array[CardInstance]) -> bool:
	if stack.size() > recipe.requires.size():
		return false
	for i in stack.size():
		if not fits(recipe.requires[i], stack[i]):
			return false
	return true


## Would placing `card` on top of `stack` keep it on the path of some known recipe?
static func accepts_next(known: Array[RecipeDef], stack: Array[CardInstance], card: CardInstance) -> bool:
	var next: Array[CardInstance] = stack.duplicate()
	next.append(card)
	for r in known:
		if is_prefix(r, next):
			return true
	return false


## Combo Stack: does `card` on the right end continue (or start) a recipe from some card at the
## Counter's tail? Used for the gold / orange drop highlight.
static func tail_accepts(known: Array[RecipeDef], stack: Array[CardInstance], card: CardInstance) -> bool:
	var longest := 0
	for r in known:
		longest = maxi(longest, r.requires.size())
	for s in range(maxi(0, stack.size() - longest + 1), stack.size() + 1):
		if accepts_next(known, stack.slice(s), card):
			return true
	return false


## Combo Stack: the recipe the Counter's tail is half-way through (the longest tail that is the
## start of an unfinished recipe; ties: the shorter recipe). { recipe: RecipeDef or null,
## done: int, next: String (the next step's requirement) }.
static func building(known: Array[RecipeDef], stack: Array[CardInstance]) -> Dictionary:
	var out := {recipe = null, done = 0, next = ""}
	for s in stack.size():
		var tail := stack.slice(s)
		for r in known:
			if tail.size() >= r.requires.size() or not is_prefix(r, tail):
				continue
			if out.recipe == null or tail.size() > out.done \
					or (tail.size() == out.done and r.requires.size() < out.recipe.requires.size()):
				out.recipe = r
				out.done = tail.size()
				out.next = r.requires[tail.size()]
		if out.recipe != null:
			return out
	return out


## Menu Board: how far `recipe` is, counting the Counter's tail (the longest tail that is the start
## of it) and the hand. { recipe, done: steps already on the Counter, uids: Array[int] per step (the
## hand card that fills it, -1 = on the Counter or missing), cards: the id of the card on each step
## ("" = missing), missing: int, cost: Heat of those cards,
## ready: nothing missing and the cards cost at most `heat` }. A finished dish at the tail counts as 0 done.
static func progress(recipe: RecipeDef, stack: Array[CardInstance], hand: Array[CardInstance], heat := 99) -> Dictionary:
	var n := recipe.requires.size()
	var best := {}
	for done in range(mini(n - 1, stack.size()), -1, -1):
		if not is_prefix(recipe, stack.slice(stack.size() - done)):
			continue
		var uids: Array[int] = []
		uids.resize(n)
		uids.fill(-1)
		var cards: Array[String] = []
		cards.resize(n)
		for i in done:
			cards[i] = stack[stack.size() - done + i].def.id
		var missing := 0
		var cost := 0
		# Named ingredients first, so "any Veggie" never takes the one card another step needs.
		for named in [true, false]:
			for i in range(done, n):
				if recipe.requires[i].begins_with("card:") != named:
					continue
				var pick: CardInstance = null
				for c in hand:
					if fits(recipe.requires[i], c) and not uids.has(c.uid) and (pick == null or c.def.cost < pick.def.cost):
						pick = c
				if pick:
					uids[i] = pick.uid
					cards[i] = pick.def.id
					cost += pick.def.cost
				else:
					missing += 1
		if best.is_empty() or missing < best.missing:
			best = {recipe = recipe, done = done, uids = uids, cards = cards, missing = missing, cost = cost,
					ready = missing == 0 and cost <= heat}
	return best


## The Order Ticket over a station (ART_DIRECTION §6.3).
## { state: "empty" | "building" | "perfect" | "cooked" | "improvised", recipe: RecipeDef or null,
##   steps: Array of { req: String, state: "done" | "next" | "todo" }, garnish: int }
## A finished dish wins over one still being built; while building, the recipe closest to done
## (then the strongest) is shown with its next step.
static func ticket(known: Array[RecipeDef], stack: Array[CardInstance]) -> Dictionary:
	var out := {state = "empty", recipe = null, steps = [], garnish = 0}
	if stack.is_empty():
		return out
	var dish := best_dish(known, stack)
	if dish:
		var perfect := in_order(dish, stack)
		out.state = "perfect" if perfect else "cooked"
		out.recipe = dish
		out.garnish = stack.size() - dish.requires.size()
		for req in dish.requires:
			out.steps.append({req = req, state = "done"})
		return out
	var best: RecipeDef = null
	for r in known:
		if not is_prefix(r, stack):
			continue
		if best == null or r.requires.size() - stack.size() < best.requires.size() - stack.size() 				or (r.requires.size() == best.requires.size() and r.power() > best.power()):
			best = r
	if best == null:
		out.state = "improvised"
		return out
	out.state = "building"
	out.recipe = best
	for i in best.requires.size():
		var st := "done" if i < stack.size() else ("next" if i == stack.size() else "todo")
		out.steps.append({req = best.requires[i], state = st})
	return out


## The dish the board cooks into: a Perfect Order match first, then more slots, then power.
## Returns null when nothing matches (Improvised Dish).
static func best_dish(known: Array[RecipeDef], plate: Array[CardInstance]) -> RecipeDef:
	var best: RecipeDef = null
	var best_key: Array[int] = []
	for r in known:
		if missing_count(r, plate) != 0:
			continue
		var key: Array[int] = [int(in_order(r, plate)), r.requires.size(), r.power()]
		# Strictly better only: ties keep the earlier recipe (stable, like the TS sort).
		if best == null or _better(key, best_key):
			best = r
			best_key = key
	return best


# ---------------------------------------------------------------- Combo Stack (GDD §4.3)

## Every contiguous run of `stack` that matches a recipe in its exact order:
## Array of { recipe, from, to } (card indices, inclusive), sorted by `from`.
static func windows(known: Array[RecipeDef], stack: Array[CardInstance]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in known:
		var n := r.requires.size()
		if n == 0:
			continue
		for s in stack.size() - n + 1:
			var ok := true
			for i in n:
				if not fits(r.requires[i], stack[s + i]):
					ok = false
					break
			if ok:
				out.append({recipe = r, from = s, to = s + n - 1})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.from < b.from or (a.from == b.from and a.to < b.to))
	return out


## The dishes on a Counter: the split with the most raw damage where two dishes share at most
## one card. { dishes: Array of {recipe, from, to}, links: PackedInt32Array (shared card
## indices), chains: int (touching same-cuisine pairs, HOME never chains), filler:
## PackedInt32Array (cards in no dish), base: int (dish bases only), add: int (1 + dish Mult +
## Links) }. Duel.combo_score adds Quality and the multipliers.
static func find_dishes(known: Array[RecipeDef], stack: Array[CardInstance], chain_mult := 1.5) -> Dictionary:
	var wins := windows(known, stack)
	if wins.is_empty():
		return _combo_eval(stack, [], chain_mult)
	var q := plate_quality(stack)
	var state := {raw = float(q), chosen = []}
	_combo_pick(wins, 0, [], q, 1, 1.0, chain_mult, state)
	return _combo_eval(stack, state.chosen, chain_mult)


## Walks every valid split, carrying its base (Quality + dish bases), add and chain factor along,
## so only the winner is written out by _combo_eval.
static func _combo_pick(wins: Array[Dictionary], i: int, chosen: Array, base: int, add: int, chain: float,
		chain_mult: float, state: Dictionary) -> void:
	if i == wins.size():
		var raw := base * add * chain
		if raw > state.raw:
			state.raw = raw
			state.chosen = chosen.duplicate()
		return
	var w: Dictionary = wins[i]
	var r: RecipeDef = w.recipe
	var p: Dictionary = chosen.back() if not chosen.is_empty() else {}
	if p.is_empty() or w.from >= p.to:
		var more := r.combo_mult() + (1 if not p.is_empty() and w.from == p.to else 0)
		var c := chain
		if not p.is_empty() and w.from <= p.to + 1 and r.cuisine == p.recipe.cuisine and r.cuisine != RecipeDef.HOME:
			c *= chain_mult
		chosen.append(w)
		_combo_pick(wins, i + 1, chosen, base + r.combo_base(), add + more, c, chain_mult, state)
		chosen.pop_back()
		# Nothing later collides with this dish: leaving it out can never score more (2-step dishes may
		# sit between two chained ones, so those still try both).
		if r.requires.size() > 2 and (i + 1 == wins.size() or wins[i + 1].from >= w.to):
			return
	_combo_pick(wins, i + 1, chosen, base, add, chain, chain_mult, state)


static func _combo_eval(stack: Array[CardInstance], chosen: Array, chain_mult: float) -> Dictionary:
	var base := 0
	var add := 1
	var links := PackedInt32Array()
	var chains := 0
	var used := {}
	for k in chosen.size():
		var d: Dictionary = chosen[k]
		var r: RecipeDef = d.recipe
		base += r.combo_base()
		add += r.combo_mult()
		for i in range(d.from, d.to + 1):
			used[i] = true
		if k > 0:
			var p: Dictionary = chosen[k - 1]
			if d.from == p.to:
				links.append(d.from)
			if d.from <= p.to + 1 and r.cuisine == p.recipe.cuisine and r.cuisine != RecipeDef.HOME:
				chains += 1
	add += links.size()
	var filler := PackedInt32Array()
	for i in stack.size():
		if not used.has(i):
			filler.append(i)
	var q := plate_quality(stack)
	var raw := (q + base) * add * pow(chain_mult, chains)
	return {dishes = chosen.duplicate(), links = links, chains = chains, filler = filler, base = base, add = add, raw = raw}


static func _better(a: Array[int], b: Array[int]) -> bool:
	for i in a.size():
		if a[i] != b[i]:
			return a[i] > b[i]
	return false
