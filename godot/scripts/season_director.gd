class_name SeasonDirector
extends Node
## Owns the calendar run (GDD §5): the Season, its Inspector tuning and the run save file.
## A system node in main.tscn; Main shows the hub, Arena and shops and plays the duels.
## Pure rules live in Season and RunState; this node copies its tuning into them and saves.

## Where the run is saved (GDD §5.9). On the Web export user:// lives in IndexedDB.
@export var save_path := "user://run.save"
## Off = never read or write the save (tests, replaying from a seed).
@export var persist := true
## 0 = a new random seed every run. Anything else replays the same offers.
@export var run_seed := 0

@export_group("Calendar (GDD §5.1)")
## Free days between the tutorial (Day 1) and the Championship.
@export_range(1, 12) var free_days := 6
@export var tutorial_enemy := "tony"
## Cards Apis is sure to draw first against the tutorial rival: a short recipe (Bread + Butter =
## Toast, Mult ×2) so the first Serve already shows the multiplier.
@export var tutorial_opening := PackedStringArray(["bread", "butter"])
## Arena rivals and Championship qualifiers are rolled grunts (GruntGen). Their level never falls
## below 1 + one per this many days from Day 2, even if you do not level up.
@export_range(1, 6) var day_level_every := 2
@export var elite := "elodie"
@export var boss := "bruno"

@export_group("Rewards (GDD §5.3)")
@export_range(0, 500) var tutorial_tips := 100
@export_range(0, 200) var tutorial_xp := 35
@export_range(0, 500) var easy_tips := 40
@export_range(0, 500) var even_tips := 70
@export_range(0, 500) var hard_tips := 140
@export_range(0, 200) var easy_xp := 20
@export_range(0, 200) var even_xp := 35
@export_range(0, 200) var hard_xp := 55
## Share of your Tips lost on a free-day loss.
@export_range(0.0, 1.0, 0.05) var loss_tips_fraction := 0.3
## Share of your Tips lost on a Hard loss (lower = a bold try is cheaper to fail).
@export_range(0.0, 1.0, 0.05) var hard_loss_tips_fraction := 0.15
## Card rewards after a win per tier: each is pick 1 of 3 or skip, one from the rival's kitchen.
@export_range(0, 3) var easy_cards := 0
@export_range(0, 3) var even_cards := 1
@export_range(0, 3) var hard_cards := 2
@export_range(0, 100) var loss_xp := 5
## After a Hard win, one of the 3 reward cards is at least this rarity (0 Common, 1 Uncommon,
## 2 Rare, 3 Signature). Uncommon for now: the only Rare card is Flambé.
@export_range(0, 3) var hard_reward_rarity := 1

@export_group("Levels (GDD §5.5)")
@export_range(10, 500) var xp_first := 50
@export_range(0, 200) var xp_step := 25
## Max Confidence gained per level.
@export_range(0, 50) var level_confidence := 10
## Level that adds +1 card drawn per turn.
@export_range(2, 20) var draw_level := 3
## Level that adds +1 Heat per turn.
@export_range(2, 20) var heat_level := 5
## Regular rivals: Confidence × (1 + this × (level − 1)).
@export_range(0.0, 0.5, 0.01) var rival_confidence_per_level := 0.15
## Rival HP v2 (GDD §4.1): base Confidence × this per Arena tier (the tutorial uses Easy).
## Tuned with tests/combo_balance.gd (7 Dec), then the Arena pass with tests/run_sim.gd (12 Dec): Easy is
## for a new player (~85-95 % wins), Even asks for a real deck (~75-90 % for a careful player).
@export_range(0.5, 30.0, 0.5) var easy_hp := 2.5
@export_range(0.5, 30.0, 0.5) var even_hp := 5.0
@export_range(0.5, 30.0, 0.5) var hard_hp := 6.0
## The boss (Championship final) uses this instead of hard_hp: its base Confidence is already ~2.5× a grunt's.
@export_range(0.5, 30.0, 0.25) var boss_hp := 4.5
## The Championship elite (round 4) uses this instead of hard_hp.
@export_range(0.5, 30.0, 0.25) var elite_hp := 9.0
## How hard rivals hit per Arena tier: × the rival's pressure_scale (Pressure, Spicy, Composure).
## Tuned with tests/combo_balance.gd (8 Dec, audit C5): Hard and the elite were too soft.
@export_range(0.5, 3.0, 0.05) var easy_pressure := 0.7
@export_range(0.5, 3.0, 0.05) var even_pressure := 1.3
@export_range(0.5, 3.0, 0.05) var hard_pressure := 1.7
@export_range(0.5, 3.0, 0.05) var boss_pressure := 1.0
@export_range(0.5, 3.0, 0.05) var elite_pressure := 2.3
## Rival hits × (1 + this × (level − 1)).
@export_range(0.0, 0.5, 0.01) var rival_pressure_per_level := 0.0
## Regulars at this level or higher start with one random Flow modifier.
@export_range(1, 20) var rival_modifier_level := 3

@export_group("Championship (GDD §5.4)")
## Share of max Confidence restored after each won round.
@export_range(0.0, 1.0, 0.05) var championship_heal := 0.4
## Qualifiers (rounds 1-3): rival HP and hit multipliers, like the Arena tiers above (they used Even's before 13 Dec).
@export_range(0.5, 30.0, 0.25) var qualifier_hp := 4.0
@export_range(0.5, 3.0, 0.05) var qualifier_pressure := 0.9
## Levels each qualifier adds over the one before (0 = all three at the Championship level).
@export_range(0, 3) var qualifier_level_step := 0

@export_group("Shops (GDD §5.6–5.8)")
## Price range per rarity: Common, Uncommon, Rare, Signature.
@export var card_prices: Array[Vector2i] = [Vector2i(45, 60), Vector2i(80, 100), Vector2i(140, 170), Vector2i(220, 260)]
## Level each rarity unlocks at: Common, Uncommon, Rare, Signature.
@export var rarity_levels: PackedInt32Array = [1, 2, 3, 4]
@export_range(1, 8) var market_cards := 5
@export_range(0, 500) var tool_price := 150
@export var book_prices := Vector2i(150, 220)
## Discount on the book on sale each day.
@export_range(0.0, 0.9, 0.05) var book_sale := 0.25
@export_range(0, 500) var notes_price := 60
@export_range(1, 12) var notes_from_day := 3
@export_range(0, 500) var removal_price := 50
@export_range(0, 200) var removal_step := 25
@export_group("")

var season: Season


## A new calendar run around `run`.
func start(run: RunState) -> Season:
	season = tune(Season.start(run, run_seed if run_seed != 0 else randi()))
	return season


func has_save() -> bool:
	return persist and FileAccess.file_exists(save_path)


## Load the saved run (null when there is none or it is unreadable).
func load_saved() -> Season:
	if not has_save():
		return null
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return null
	var data = f.get_var()
	if not data is Dictionary:
		return null
	var s := tune(Season.new())
	if not Season.restore(s, data):
		return null
	season = s
	return season


func save() -> void:
	if not persist or season == null:
		return
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_var(season.to_dict())


func delete_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)


## Copy the Inspector tuning into `s` (the Gauntlet reuses it for the shared values).
func tune(s: Season) -> Season:
	s.free_days = free_days
	s.tutorial_enemy = tutorial_enemy
	s.tutorial_opening = tutorial_opening
	s.day_level_every = day_level_every
	s.elite = elite
	s.boss = boss
	s.tutorial_tips = tutorial_tips
	s.tutorial_xp = tutorial_xp
	s.win_tips = {easy = easy_tips, even = even_tips, hard = hard_tips}
	s.win_xp = {easy = easy_xp, even = even_xp, hard = hard_xp}
	s.loss_tips_fraction = loss_tips_fraction
	s.hard_loss_tips_fraction = hard_loss_tips_fraction
	s.card_picks = {easy = easy_cards, even = even_cards, hard = hard_cards}
	s.loss_xp = loss_xp
	s.hard_reward_rarity = hard_reward_rarity
	s.xp_first = xp_first
	s.xp_step = xp_step
	s.level_confidence = level_confidence
	s.draw_level = draw_level
	s.heat_level = heat_level
	s.rival_confidence_per_level = rival_confidence_per_level
	s.tier_hp = {easy = easy_hp, even = even_hp, hard = hard_hp}
	s.boss_hp = boss_hp
	s.elite_hp = elite_hp
	s.tier_pressure = {easy = easy_pressure, even = even_pressure, hard = hard_pressure}
	s.boss_pressure = boss_pressure
	s.elite_pressure = elite_pressure
	s.rival_pressure_per_level = rival_pressure_per_level
	s.rival_modifier_level = rival_modifier_level
	s.championship_heal = championship_heal
	s.qualifier_hp = qualifier_hp
	s.qualifier_pressure = qualifier_pressure
	s.qualifier_level_step = qualifier_level_step
	s.card_prices = card_prices
	s.rarity_levels = rarity_levels
	s.market_cards = market_cards
	s.tool_price = tool_price
	s.book_prices = book_prices
	s.book_sale = book_sale
	s.notes_price = notes_price
	s.notes_from_day = notes_from_day
	s.removal_price = removal_price
	s.removal_step = removal_step
	return s
