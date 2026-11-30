class_name RunDirector
extends Node
## Owns the run (LEVEL_DESIGN.md §2): the RunState and the Course walked through the district.
## A system node in main.tscn; Main shows its steps on the Course Path and plays the duels.
## Pure rules live in RunState and Course, this node only holds them and the Inspector tuning.

## The district this run walks (data/courses/*.tres).
@export var course_def: CourseDef
## Practice Kitchen Rest: share of max Confidence restored (GDD §5.4).
@export_range(0.0, 1.0, 0.05) var rest_fraction := 0.3
## 0 = a new random seed every run. Anything else replays the same course draws and rewards.
@export var run_seed := 0
@export_group("Rewards (LEVEL_DESIGN.md §4)")
## Cards offered after a duel win (pick 1 or skip).
@export_range(1, 5) var reward_cards := 3
## Chance that one slot comes from the beaten rival's kitchen pool ("Learn their kitchen").
@export_range(0.0, 1.0, 0.05) var kitchen_chance := 1.0
## How much likelier a card is when a recipe you mastered uses it.
@export_range(1.0, 5.0, 0.25) var build_weight := 2.0
## Chance an Elite drops a Recipe Book you do not own.
@export_range(0.0, 1.0, 0.05) var elite_book_chance := 0.33
## Kitchen Tools an Elite offers (pick 1 or skip). 0 = none.
@export_range(0, 3) var elite_tools := 2
@export_group("")

var run: RunState
var course: Course
## The option being played right now ({} between steps).
var current := {}
var _rewards_rng: SeededRng


## Start walking the course with a fresh RunState.
func begin(state: RunState) -> void:
	run = state
	var s := run_seed if run_seed != 0 else randi()
	course = Course.start(course_def, s)
	_rewards_rng = SeededRng.stream(s, "rewards")
	current = {}


## Card reward for beating `enemy` (Rewards.card_offer with this node's tuning).
func card_offer(enemy: EnemyDef) -> Array[Dictionary]:
	return Rewards.card_offer(run, enemy, _rewards_rng, reward_cards, kitchen_chance, build_weight)


## Elite book drop: a book id, or "" (no drop this time).
func book_drop() -> String:
	return Rewards.book_drop(run, _rewards_rng, elite_book_chance)


## Elite Kitchen Tool offer: tools you do not own (may be empty).
func tool_offer() -> Array[ToolDef]:
	return Rewards.tool_offer(run, _rewards_rng, elite_tools)


func options() -> Array[Dictionary]:
	return course.options()


## Pick encounter card `i`; returns the option (kind + enemy).
func choose(i: int) -> Dictionary:
	current = course.choose(i)
	return current


## The run is won once the boss falls (the course has no steps left).
func finished() -> bool:
	return course != null and course.done() and not run.over


## ROUND N for the announcer: the Nth fight of the run.
func round_number() -> int:
	return course.fights_passed()


func rest_amount() -> int:
	return roundi(run.max_confidence * rest_fraction)


func rest() -> int:
	return run.rest(rest_fraction)


## Progress strip: one entry per step. Passed steps show the kind you picked; steps ahead show
## their kind when every option shares it (duel, elite, boss, practice), otherwise "stop".
func strip() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in course_def.steps.size():
		var kind := "stop"
		var state := "locked"
		if k < course.history.size():
			kind = course.history[k].pick.kind
			state = "done"
		else:
			var kinds := {}
			for text in course_def.steps[k].options:
				kinds[Course.parse(text).kind] = true
			if kinds.size() == 1:
				kind = kinds.keys()[0]
			if k == course.index:
				state = "current"
		out.append({kind = kind, state = state})
	return out
