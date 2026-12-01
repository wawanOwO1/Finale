class_name Course
extends RefCounted
## Walks a CourseDef (LEVEL_DESIGN.md §2). Pure logic, no nodes: the RunDirector owns one per
## run and the Course Path view shows `options()`.
##
## An option is a Dictionary {kind, enemy}: kind = "duel" | "elite" | "boss" | "shop" | "event" |
## "practice", enemy = EnemyDef id for the fights ("" otherwise).
## Draw rules for steps with `draw` > 0 (non-fight steps):
##   - never the kind you picked at the previous non-fight step (no Shop → Shop);
##   - if no earlier draw step offered a Shop, the last one always does.

const FIGHTS: PackedStringArray = ["duel", "elite", "boss"]

var def: CourseDef
## Index of the current step (== steps.size() when the course is done).
var index := 0
## What was offered and picked at each passed step: [{options: Array, pick: Dictionary}].
var history: Array[Dictionary] = []

var _rng: SeededRng
var _options: Array[Dictionary] = []


static func start(course: CourseDef, run_seed: int) -> Course:
	var c := Course.new()
	c.def = course
	c._rng = SeededRng.stream(run_seed, "course")
	c._build()
	return c


func done() -> bool:
	return index >= def.steps.size()


func step() -> CourseStepDef:
	return null if done() else def.steps[index]


## The encounter cards of the current step (empty when done).
func options() -> Array[Dictionary]:
	return _options


## Pick option `i` of the current step and move on. Returns the picked option ({} if invalid).
func choose(i: int) -> Dictionary:
	if done() or i < 0 or i >= _options.size():
		return {}
	var pick := _options[i]
	history.append({options = _options.duplicate(), pick = pick})
	index += 1
	_build()
	return pick


## Number of fights in the course, and how many are behind you ("ROUND N").
func fights_passed() -> int:
	return history.filter(func(h: Dictionary) -> bool: return is_fight(h.pick)).size()


static func is_fight(option: Dictionary) -> bool:
	return option.get("kind", "") in FIGHTS


static func parse(text: String) -> Dictionary:
	var parts := text.split(":", true, 1)
	return {kind = parts[0], enemy = parts[1] if parts.size() > 1 else ""}


# ---------------------------------------------------------------- building a step

func _build() -> void:
	_options = []
	if done():
		return
	var s := def.steps[index]
	var all: Array[Dictionary] = []
	for text in s.options:
		var o := parse(text)
		if o.kind == "duel" and o.enemy == "leftover":
			for left in _leftovers():
				if not all.has(left):
					all.append(left)
		elif not all.has(o):
			all.append(o)
	_options = _draw(all, s.draw) if s.draw > 0 else all


## Duels an earlier step offered that were not picked (Rosa or Marco, LEVEL_DESIGN.md §2).
func _leftovers() -> Array[Dictionary]:
	var picked: Array[Dictionary] = []
	for h in history:
		picked.append(h.pick)
	var out: Array[Dictionary] = []
	for h in history:
		for o: Dictionary in h.options:
			if o.kind == "duel" and not picked.has(o) and not out.has(o):
				out.append(o)
	return out


func _draw(pool: Array[Dictionary], n: int) -> Array[Dictionary]:
	var last_kind := ""
	var shop_offered := false
	for k in history.size():
		if def.steps[k].draw > 0:
			last_kind = history[k].pick.kind
			for o: Dictionary in history[k].options:
				shop_offered = shop_offered or o.kind == "shop"
	var candidates: Array[Dictionary] = []
	candidates.assign(pool.filter(func(o: Dictionary) -> bool: return o.kind != last_kind))
	if candidates.is_empty():
		candidates = pool.duplicate()
	var out: Array[Dictionary] = []
	var shop := {kind = "shop", enemy = ""}
	if not shop_offered and _is_last_draw() and candidates.has(shop):
		out.append(shop)
		candidates.erase(shop)
	_rng.shuffle(candidates)
	while out.size() < n and not candidates.is_empty():
		out.append(candidates.pop_front())
	return out


func _is_last_draw() -> bool:
	for k in range(index + 1, def.steps.size()):
		if def.steps[k].draw > 0:
			return false
	return true
