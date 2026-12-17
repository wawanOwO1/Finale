class_name GauntletDirector
extends Node
## Owns the Gauntlet (GAUNTLET.md, GDD §5.11): its Inspector tuning and the records file. A system
## node in main.tscn next to SeasonDirector; shop prices, level stats and grunt scaling are read from
## that node, so they are not tuned twice. Main plays the tables and shows the screens.

## The Season's director: shared tuning (shops, levels, grunt level scaling, tutorial).
@export var season_director: SeasonDirector
## Runs, champions and the furthest table (GDD §5.11). On the Web export user:// lives in IndexedDB.
@export var records_path := "user://gauntlet.save"
## Off = never read or write the records (tests).
@export var persist := true
## 0 = a new random seed every run.
@export var run_seed := 0

@export_group("Tables")
## The Head Chef of each Ante.
@export var head_chefs := PackedStringArray(["rosa", "elodie", "bruno"])
## Rival HP: base Confidence × this (then the grunt level scaling). Tony is the Season's Day 1 tutorial.
@export_range(0.5, 30.0, 0.25) var tutorial_hp := 2.5
@export_range(0.5, 30.0, 0.25) var small_hp := 2.0
@export_range(0.5, 30.0, 0.25) var big_hp := 3.0
## How hard rivals hit: × the rival's pressure_scale.
@export_range(0.3, 3.0, 0.05) var tutorial_pressure := 0.7
@export_range(0.3, 3.0, 0.05) var small_pressure := 0.75
@export_range(0.3, 3.0, 0.05) var big_pressure := 0.95
## Head Chef HP and hit multipliers per Ante (Rosa, Élodie, Bruno). Bruno's base Confidence is ~2.5× the others'.
@export var head_hp := PackedFloat32Array([3.0, 6.0, 4.5])
@export var head_pressure := PackedFloat32Array([0.9, 1.4, 1.0])

@export_group("Rewards")
@export_range(0, 500) var small_tips := 40
@export_range(0, 500) var big_tips := 70
@export_range(0, 500) var head_tips := 140
## Card picks after a win (pick 1 of 3 or skip). The Head Chef's pick holds one Uncommon or better.
@export_range(0, 3) var small_cards := 0
@export_range(0, 3) var big_cards := 1
@export_range(0, 3) var head_cards := 1
## Max Confidence per level (a level per Head Chef win).
@export_range(0, 50) var level_confidence := 15
## Skip Tags: Windfall Tips, Thick Apron max Confidence.
@export_range(0, 300) var tag_tips := 60
@export_range(0, 50) var tag_confidence := 10
## Level each card rarity unlocks at in the Market: Common, Uncommon, Rare, Signature.
@export var rarity_levels: PackedInt32Array = [1, 1, 2, 3]
@export_group("")

var gauntlet: Gauntlet


## A new Gauntlet around `run`.
func start(run: RunState) -> Gauntlet:
	var g := Gauntlet.start_gauntlet(run, run_seed if run_seed != 0 else randi())
	if season_director:
		season_director.tune(g)
	g.head_chefs = head_chefs
	g.tier_hp = {easy = tutorial_hp, small = small_hp, big = big_hp}
	g.tier_pressure = {easy = tutorial_pressure, small = small_pressure, big = big_pressure}
	g.head_hp = head_hp
	g.head_pressure = head_pressure
	# Named Head Chefs use head_hp, not the Season's elite / boss values.
	g.elite = ""
	g.boss = ""
	g.table_tips = {small = small_tips, big = big_tips, boss = head_tips}
	g.table_cards = {small = small_cards, big = big_cards, boss = head_cards}
	g.level_confidence = level_confidence
	g.tag_tips = tag_tips
	g.tag_confidence = tag_confidence
	g.rarity_levels = rarity_levels
	gauntlet = g
	return g


## {runs, champions, best_table (tables cleared in the best run, 9 = Champion)}.
func records() -> Dictionary:
	var out := {runs = 0, champions = 0, best_table = 0}
	if not persist or not FileAccess.file_exists(records_path):
		return out
	var f := FileAccess.open(records_path, FileAccess.READ)
	var data = f.get_var() if f else null
	if data is Dictionary:
		for k in out:
			out[k] = int(data.get(k, 0))
	return out


## Write the finished run into the records. Returns {old: the records before, new_best: bool}.
func record(g: Gauntlet) -> Dictionary:
	var old := records()
	var rec := old.duplicate()
	rec.runs += 1
	if g.status == "won":
		rec.champions += 1
	rec.best_table = maxi(rec.best_table, g.tables_cleared())
	if persist:
		var f := FileAccess.open(records_path, FileAccess.WRITE)
		if f:
			f.store_var(rec)
	return {old = old, new_best = g.tables_cleared() > int(old.best_table)}


## "Best: Ante 2 · Big table" for the title screen ("" before the first run).
static func best_text(rec: Dictionary) -> String:
	if int(rec.runs) == 0:
		return "9 duels  ·  about 25 minutes"
	if int(rec.champions) > 0:
		return "Champion %d×  ·  %d runs" % [rec.champions, rec.runs]
	var t: int = rec.best_table
	return "Best: Ante %d, %s  ·  %d runs" % [mini(3, t / 3 + 1), Gauntlet.BLIND_NAMES[Gauntlet.BLINDS[t % 3]], rec.runs]
