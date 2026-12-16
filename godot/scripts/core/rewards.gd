class_name Rewards
extends RefCounted
## Run rewards (LEVEL_DESIGN.md §4). Pure logic, no nodes: the RunDirector rolls them with the
## run's `rewards` stream, Main shows them on the Course Path screen.
##
## Card offer after a duel: `size` different cards. One slot ("Learn their kitchen", §4.2) comes
## from the beaten rival's kitchen pool; the rest from the general pool, where cards a mastered
## recipe uses are `build_weight` times as likely (rewards lean toward your build).

## The basics: the general pool only offers one when the run's starting kitchen does not have it
## (a Bakery run can buy Bread). Without a run, never.
const STARTER_ONLY: PackedStringArray = ["egg", "bread", "tomato", "butter", "quickChop", "deepBreath"]


## The general reward pool, sorted by id so an offer is reproducible from a seed. With a run, cards
## that need a Recipe Book the run does not own (CardDef.needs_book) are left out.
static func general_pool(run: RunState = null) -> Array[CardDef]:
	var out: Array[CardDef] = []
	for c: CardDef in GameDB.all("cards"):
		if c.special == "" and not _basic(c, run) and _offered(c, run):
			out.append(c)
	out.sort_custom(func(a: CardDef, b: CardDef) -> bool: return a.id < b.id)
	return out


static func _basic(c: CardDef, run: RunState) -> bool:
	return STARTER_ONLY.has(c.id) and (run == null or run.kitchen_cards().has(c))


static func _offered(c: CardDef, run: RunState) -> bool:
	return run == null or c.needs_book == "" or run.has_book(c.needs_book)


## [{card: CardDef, kitchen: bool}]: general cards first, the kitchen card (if any) last.
## `kitchen_chance` < 1 makes the kitchen slot appear only sometimes (LEVEL_DESIGN.md §4.2).
## `min_rarity` > 0: the first general card is of that CardDef.Rarity or higher (a Hard win, GDD §5.3).
static func card_offer(run: RunState, enemy: EnemyDef, rng: SeededRng, size := 3,
		kitchen_chance := 1.0, build_weight := 2.0, min_rarity := 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kitchen: CardDef = null
	if enemy and not enemy.kitchen_pool.is_empty() and rng.next() < kitchen_chance:
		var pool := enemy.kitchen_pool.filter(func(c: CardDef) -> bool: return _offered(c, run))
		if pool.is_empty():
			pool = enemy.kitchen_pool.duplicate()
		pool.sort_custom(func(a: CardDef, b: CardDef) -> bool: return a.id < b.id)
		kitchen = pool[rng.index(pool.size())]
	var recipes := run.recipes()
	var candidates: Array[CardDef] = []
	candidates.assign(general_pool(run).filter(func(c: CardDef) -> bool: return c != kitchen))
	var weights: Array[float] = []
	for c in candidates:
		weights.append(build_weight if not Almanac.uses_of(c, recipes).is_empty() else 1.0)
	var general := size - (1 if kitchen else 0)
	while out.size() < general and not candidates.is_empty():
		var i := _weighted(weights, rng)
		if out.is_empty() and min_rarity > 0:
			# Only cards of the rarity asked for can win the first slot (if any are left).
			var w := weights.duplicate()
			for j in candidates.size():
				if candidates[j].rarity < min_rarity:
					w[j] = 0.0
			if w.any(func(x: float) -> bool: return x > 0.0):
				i = _weighted(w, rng)
		out.append({card = candidates[i], kitchen = false})
		candidates.remove_at(i)
		weights.remove_at(i)
	if kitchen:
		out.append({card = kitchen, kitchen = true})
	return out


## An Elite's book drop (LEVEL_DESIGN.md §4.1): a random book you do not own, or "" when the
## roll misses or you own them all.
static func book_drop(run: RunState, rng: SeededRng, chance: float) -> String:
	if rng.next() >= chance:
		return ""
	var left: PackedStringArray = []
	for id in GameDB.ALL_BOOKS:
		if not run.has_book(id):
			left.append(id)
	return "" if left.is_empty() else left[rng.index(left.size())]


## An Elite's Kitchen Tool offer (LEVEL_DESIGN.md §4.1): up to `size` different tools you do not
## own, in a random order. Empty when you own them all.
static func tool_offer(run: RunState, rng: SeededRng, size := 2) -> Array[ToolDef]:
	var left: Array[ToolDef] = []
	left.assign(GameDB.tools().filter(func(t: ToolDef) -> bool: return not run.has_tool(t.id)))
	var out: Array[ToolDef] = []
	while out.size() < size and not left.is_empty():
		out.append(left.pop_at(rng.index(left.size())))
	return out


static func _weighted(weights: Array[float], rng: SeededRng) -> int:
	var total := 0.0
	for w in weights:
		total += w
	var roll := rng.next() * total
	for i in weights.size():
		roll -= weights[i]
		if roll < 0.0:
			return i
	return weights.size() - 1
