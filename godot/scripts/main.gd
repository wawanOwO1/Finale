extends Node
## Entry point. With `use_course` on, a run is played: the calendar run (GDD §5: hub, Arena,
## Championship) through the SeasonDirector node, or with `calendar` off the older Course Path
## (LEVEL_DESIGN.md §2) through the RunDirector node. Off, it replays one duel against `enemy_id`.

## Play a full run. Off = the single duel below (tests, matchup checks).
@export var use_course := true
## The run is the calendar (GDD §5): hub, daily Arena duels, Championship. Off = the old Course Path.
@export var calendar := true
## Single-duel rival (and the rival of the duel in progress during a run).
@export_enum("tony", "rosa", "marco", "elodie", "bruno") var enemy_id := "tony"
## Starter deck + status cards and all four Recipe Books.
@export var dev_deck := false
## 100 = Signature Dish in hand from turn 1.
@export_range(0, 100) var start_hype := 0
@export_group("Balance (GRAND_DESIGN §8 G, check with tests/balance.gd)")
## Apis's Confidence at the start of a duel.
@export_range(10, 300) var player_confidence := Duel.PLAYER_CONFIDENCE
## Chef's Flow: Perfect Serves needed for each modifier; the last value repeats.
@export var player_flow: PackedInt32Array = Duel.PLAYER_FLOW
## Rival Pressure × this. A run is 5 fights on one Confidence bar; check with tests/run_balance.gd (-- dmg=0.6).
@export_range(0.3, 1.5, 0.05) var rival_pressure := 1.0
@export_group("Cuisine (GDD §4.11)")
## Flat Pressure added when your dish is the rival's weakness (after every multiplier).
@export_range(0, 30) var weakness_bonus := Duel.WEAKNESS_BONUS
## Flat Pressure taken off when your dish is their Specialty or your known Reputation.
@export_range(0, 30) var specialty_penalty := Duel.SPECIALTY_PENALTY
## Hype gained on a weakness hit.
@export_range(0, 50) var weakness_hype := Duel.WEAKNESS_HYPE
## Heat the rival loses on its next turn after a weakness hit (Stumped).
@export_range(0, 3) var stumped_heat := Duel.STUMPED_HEAT
## Serves of one cuisine before it becomes your run Reputation.
@export_range(1, 20) var reputation_threshold := RunState.REPUTATION_THRESHOLD
@export_group("")
## Run (RunState): after a win the next duel starts with the Confidence you have left.
## Off = every duel starts at full Confidence (handy for replaying one matchup).
@export var carry_confidence := true
## Vertical resolution of the 3D view when the pixel filter is on.
@export var pixel_height := 270
## Start with the pixel filter on (P / the HUD button toggles it). Only the 3D view; the HUD stays sharp.
@export var pixel_on_start := true
## Front edge of the back counter (2D, drawn over the 3D view) so the rival stands behind it.
## Hidden while a cutscene camera is live.
@export var counter_front: CanvasItem
@export_group("Focus Mode")
## Focus Mode (art/focus_mockup): no 3D chefs, no rival trays, a dimmed backdrop, and the floating
## numbers on the HUD portraits, so only cards, stations and statuses compete for the eye.
## Off = the full The Pass stage with both chefs.
@export var focus_mode := true
## Dimmer over the backdrop, shown in Focus Mode (its color is the dim).
@export var focus_dim: CanvasItem
@export_group("")

@onready var view: SubViewportContainer = $StageView
@onready var stage: Stage = $StageView/StageViewport/Stage
@onready var ui: DuelUI = $DuelUI
## Turn pacing (GRAND_DESIGN §1); timings are in its Inspector.
@onready var director: TurnDirector = $TurnDirector
## Discovery + save (GRAND_DESIGN §6); the window is the Almanac node in duel_ui.tscn.
@onready var almanac_keeper: AlmanacKeeper = $AlmanacKeeper
## Hitstop, shake, flash (FX_MASTERPLAN.md); cues are in its Inspector.
@onready var fx: FxDirector = $FxDirector
## Apis's Signature Dish cutscene (FX_MASTERPLAN.md §6.2); beats in its AnimationPlayer.
@onready var signature_cutscene: SignatureCutscene = $SignatureCutscene
## End-of-duel cutscene (§6.3) before FINISHED / YOU WINS!; beats in its AnimationPlayer.
@onready var finish_cutscene: FinishCutscene = $FinishCutscene
## The run: RunState + Course Path (LEVEL_DESIGN.md §2); course and Rest tuning in its Inspector.
@onready var run_director: RunDirector = $RunDirector
## The calendar run (GDD §5): Season, its tuning and the run save.
@onready var season_director: SeasonDirector = $SeasonDirector

var duel: Duel
## Deck, Confidence, Tips, books and Tools carried from duel to duel.
var run: RunState
## The calendar run in progress (null in Course Path / single-duel mode).
var season: Season
var pixelated := false
## Duel number shown by the announcer ("ROUND 2"). Goes up after a win.
var round_number := 1


func _ready() -> void:
	ui.restart_requested.connect(_on_result_button)
	ui.pixel_toggled.connect(func() -> void: _set_pixel(not pixelated))
	ui.card_hovered.connect(Audio.card_hover)
	view.resized.connect(func() -> void: _set_pixel(pixelated))
	_set_pixel(pixel_on_start)
	director.ui = ui
	director.hit_stop = fx.hit_stop
	fx.setup(stage, ui)
	signature_cutscene.setup(stage, ui, fx)
	fx.cutscene = signature_cutscene
	finish_cutscene.setup(stage, ui, fx)
	fx.finish = finish_cutscene
	ui.fx = fx
	ui.fx_debug().fx = fx
	ui.director = director
	ui.almanac_keeper = almanac_keeper
	director.rival_acted.connect(func(_a: Dictionary) -> void: stage.act("rival"))
	_apply_focus()
	if use_course and calendar:
		_begin_calendar()
	elif use_course:
		_begin_run()
	else:
		_start_duel()


## F11 = real fullscreen. Do not drag the window bigger than the screen instead: Windows then
## moves it, and the mouse no longer lines up with what is drawn.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F11:
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


## Focus Mode on or off (see focus_mode).
func _apply_focus() -> void:
	stage.player.visible = not focus_mode
	stage.rival.visible = not focus_mode
	if focus_dim:
		focus_dim.visible = focus_mode
	ui.focus_mode = focus_mode
	# No chef to cut to: the Signature plays its short version (no close-up).
	signature_cutscene.closeup = not focus_mode


func _process(_delta: float) -> void:
	if counter_front:
		counter_front.visible = stage.camera.current and not focus_mode
	# HUD blocks that follow the 3D stage (rival HUD, Prep Board, floating numbers).
	ui.anchors = {
		rival = _screen(stage.rival_intent_anchor),
		player = _screen(stage.player_anchor),
		board = _screen(stage.board_anchor),
		rival_stations = _screen(stage.rival_stations_anchor),
	}


## A new run: the Inspector's deck / books / Confidence until the Course Path picks them.
func _new_run() -> void:
	run = RunState.start(player_confidence, "dev" if dev_deck else RunState.START_DECK,
			GameDB.ALL_BOOKS if dev_deck else RunState.START_BOOKS)
	run.reputation_threshold = reputation_threshold


# ================================================================ run (LEVEL_DESIGN.md §2)

func _begin_run() -> void:
	_new_run()
	run_director.begin(run)
	ui.run_mode = true
	_next_step()


## The result button: Continue / New run in a run, Duel again for a single duel.
func _on_result_button() -> void:
	if not use_course:
		_start_duel()
		return
	if calendar:
		_after_calendar_duel()
		return
	run.finish_duel(duel)
	if run.over:
		_begin_run()
		return
	if not carry_confidence:
		run.confidence = run.max_confidence
	if duel.phase == "won" and not duel.enemy_def.boss:
		await _rewards(duel.enemy_def, run_director.current.get("kind", "") == "elite")
	_next_step()


## After a win (LEVEL_DESIGN.md §4): pick 1 of 3 cards (one from the rival's kitchen) or skip;
## an Elite also offers a Kitchen Tool (pick 1 or skip) and may drop a Recipe Book.
func _rewards(enemy: EnemyDef, elite: bool) -> void:
	var offer := run_director.card_offer(enemy)
	var shown: Array[Dictionary] = []
	for o in offer:
		# Offered as a reward = discovered (GRAND_DESIGN §6.2).
		almanac_keeper.almanac.discover_card(o.card.id)
		shown.append({card = o.card, ribbon = "From %s's kitchen" % enemy.name if o.kitchen else ""})
	var i := await ui.course_path().choose_card("REWARD", "Pick a card for your deck", shown,
			run_director.strip(), _run_info())
	if i >= 0:
		run.add_card(offer[i].card)
	if not elite:
		return
	var tools := run_director.tool_offer()
	if not tools.is_empty():
		var cards: Array[Dictionary] = []
		for t in tools:
			cards.append({kind = "tool", name = t.name, icon = t.icon,
					lines = PackedStringArray([t.describe(), "Kept for the whole run."])})
		var t := await _choose("Pick a Kitchen Tool", cards, "%s'S KITCHEN" % enemy.name.to_upper(), true)
		if t >= 0:
			run.add_tool(tools[t].id)
	var book_id := run_director.book_drop()
	if book_id == "":
		return
	run.add_book(book_id)
	var book := GameDB.book(book_id)
	var names := PackedStringArray()
	for r in book.recipes:
		names.append(r.name)
	await _choose("A Recipe Book!", [{kind = "book", name = book.name,
			lines = PackedStringArray(["%s left it behind." % enemy.name, "Recipes: " + ", ".join(names)])}],
			"%s DROPPED" % enemy.name.to_upper())


## Show the current step's encounter cards and play the one picked.
func _next_step() -> void:
	if _stepping:
		return
	_stepping = true
	Audio.play_music("deck")
	if run_director.finished():
		await _choose("Run complete!", [{kind = "boss", name = "New run",
				lines = PackedStringArray(["You won The Grand Plate's first round.", "Start again from Market Street."])}])
		_stepping = false
		_begin_run()
		return
	var cards: Array[Dictionary] = []
	for o in run_director.options():
		cards.append(_option_card(o))
	var o := run_director.choose(await _choose(run_director.course.step().title, cards))
	match o.kind:
		"duel", "elite", "boss":
			enemy_id = o.enemy
			_stepping = false
			_start_duel()
			return
		"practice":
			await _practice()
		_:
			await _choose("Coming soon", [{name = "Continue",
					lines = PackedStringArray(["This stop is not built yet."])}], o.kind.to_upper())
	_stepping = false
	_next_step()


var _stepping := false


func _choose(title: String, cards: Array[Dictionary], kicker := "", skip := false) -> int:
	if kicker == "":
		kicker = run_director.course_def.name.to_upper()
	return await ui.course_path().choose(kicker, title, cards, _strip(), _run_info(), skip)


func _strip() -> Array[Dictionary]:
	return _season_strip() if season else run_director.strip()


## Practice Kitchen (GDD §5.4). Only Rest is built; Upgrade / Master come with their tasks.
func _practice() -> void:
	var pick := await _choose("Pick one", [
		{kind = "practice", name = "Rest", lines = PackedStringArray(["Restore %d Confidence." % run_director.rest_amount()])},
		{name = "Upgrade a card", lines = PackedStringArray(["Coming soon"]), enabled = false},
		{name = "Master a Recipe", lines = PackedStringArray(["Coming soon"]), enabled = false},
	], "PRACTICE KITCHEN")
	if pick == 0:
		run_director.rest()


## One encounter card: fights show the rival, their cuisines and the Tips they pay.
func _option_card(o: Dictionary) -> Dictionary:
	match o.kind:
		"duel", "elite", "boss":
			var e := GameDB.enemy(o.enemy)
			var known := almanac_keeper.almanac.knows_weakness(e.id, e.weakness)
			var lines := PackedStringArray([e.title,
					"Specialty: %s" % RecipeDef.cuisine_name(e.specialty),
					"Weakness: %s" % (RecipeDef.cuisine_name(e.weakness) if known else "???")])
			if e.tips > 0:
				lines.append("+%d Tips" % e.tips)
			return {kind = o.kind, name = e.name, lines = lines}
		"practice":
			return {kind = "practice", name = "Practice Kitchen",
					lines = PackedStringArray(["Rest, upgrade a card or master a recipe."])}
		"shop":
			return {kind = "shop", name = "Shop", lines = PackedStringArray(["Cards, Recipe Books and Kitchen Tools.", "Coming soon"])}
		_:
			return {kind = o.kind, name = "Street Event", lines = PackedStringArray(["Something is happening on the street.", "Coming soon"])}


func _run_info() -> String:
	if season:
		return _season_info()
	var rep := run.reputation()
	var tool_names := PackedStringArray()
	for id in run.tools:
		tool_names.append(GameDB.tool(id).name)
	var info := "Confidence %d/%d  ·  Tips %d  ·  Deck %d cards  ·  Known for: %s" % [
			run.confidence, run.max_confidence, run.tips, run.deck.size(),
			RecipeDef.cuisine_name(rep) if rep != "" else "nothing yet"]
	if not tool_names.is_empty():
		info += "  ·  Tools: " + ", ".join(tool_names)
	return info


# ================================================================ duel

func _start_duel() -> void:
	if use_course and calendar:
		round_number = season.fight_number()
	elif use_course:
		round_number = run_director.round_number()
	# Single duel: the run still carries between duels (a win keeps the Confidence you have left,
	# a loss starts over). Restarting a duel in progress replays it from the run as it was.
	elif run == null or (duel and duel.phase == "lost"):
		_new_run()
	elif duel and duel.phase == "won":
		round_number += 1
		run.finish_duel(duel)
		if not carry_confidence:
			run.confidence = run.max_confidence
	var recipes := run.recipes()
	almanac_keeper.prepare(run.deck, recipes)
	stage.set_plate([])
	stage.crowd_still = false
	Audio.play_music("deck")
	await ui.show_cookbook(recipes)
	ui.round_number = round_number
	var enemy := GameDB.enemy(enemy_id)
	var opts := {hype = start_hype, player_flow = player_flow,
			weakness_bonus = weakness_bonus, specialty_penalty = specialty_penalty,
			weakness_hype = weakness_hype, stumped_heat = stumped_heat, rival_pressure = rival_pressure}
	if use_course and calendar:
		# The rival scaled to the fight's level, plus Apis's level stats and run modifiers (GDD §5.5).
		var r := season.rival(season.current)
		enemy = r.enemy
		opts.merge(season.duel_opts(r), true)
		ui.loss_ends_run = season.current.get("kind") == "championship"
	duel = run.new_duel(enemy, opts)
	# Visuals listen to the duel's signals; the duel never knows about them (GDD §9).
	duel.changed.connect(_sync_plate)
	duel.confidence_lost.connect(func(target: String, _amount: int, _source: String) -> void:
		stage.hit("rival" if target == "enemy" else "player"))
	_bind_chefs()
	almanac_keeper.watch(duel)
	ui.bind(duel)
	Audio.bind(duel)
	fx.bind(duel)
	_sync_plate()


## Chef clips (ANIMATION_DESIGN.md): card placed → chop, dish served → busy,
## duel over → victory / lose (held until the next duel).
func _bind_chefs() -> void:
	stage.rival.character = enemy_id
	stage.player.reset()
	stage.rival.reset()
	duel.card_played.connect(func(side: String, _card: CardInstance) -> void:
		stage.chef(side).perform("chop"))
	duel.dish_served.connect(func(side: String, _r: RecipeDef, _p: int, _q: int, _n: int) -> void:
		stage.chef(side).perform("busy"))
	duel.duel_ended.connect(func(winner: String) -> void:
		stage.chef(winner).finish("victory")
		stage.chef("enemy" if winner == "player" else "player").finish("lose"))


func _sync_plate() -> void:
	var tags: Array = []
	# 3D plate shows the fullest station (the one closest to a dish).
	var biggest: Array[CardInstance] = []
	for s: Array[CardInstance] in duel.stations:
		if s.size() > biggest.size():
			biggest = s
	for c in biggest:
		tags.append(c.def.first_tag())
	stage.set_plate(tags)


## 3D anchor → HUD (canvas) coordinates, through the SubViewport's shrink factor.
func _screen(anchor: Node3D) -> Vector2:
	return view.position + stage.screen_pos(anchor) * view.stretch_shrink


## Pixel filter: render the 3D view at ~360p, upscale it with nearest filtering, and run the
## post-process quad (outlines + posterized palette). MSAA off, or edges get smoothed back.
func _set_pixel(on: bool) -> void:
	pixelated = on
	view.stretch_shrink = maxi(1, roundi(view.size.y / pixel_height)) if on else 1
	var vp: SubViewport = view.get_node("StageViewport")
	vp.msaa_3d = Viewport.MSAA_DISABLED if on else Viewport.MSAA_2X
	stage.pixel_post.visible = on
	stage.cut_pixel_post.visible = on
	ui.set_pixel_on(on)


# ================================================================ calendar run (GDD §5)

func _begin_calendar() -> void:
	ui.run_mode = true
	season = null
	var saved := season_director.load_saved() if season_director.has_save() else null
	if saved:
		var pick := await ui.course_path().choose("FINALE", "The Grand Plate", [
			{kind = "duel", icon = "arrow", name = "Continue", lines = PackedStringArray([
				"Day %d  ·  Level %d" % [saved.day, saved.level], "%d Tips" % saved.run.tips])},
			{kind = "", icon = "book", name = "New Run", lines = PackedStringArray(["Start over from Day 1.",
				"Your saved run is lost."])},
		], [], "")
		if pick == 0:
			_use_season(saved)
			if season.duel_in_progress:
				var res := season.forfeit()
				await _choose("The duel was abandoned", [{kind = "", icon = "taunt", name = "Continue",
						lines = _result_lines(res)}], "COUNTED AS A LOSS")
			_season_loop()
			return
		season_director.delete_save()
	_new_run()
	_use_season(season_director.start(run))
	_season_loop()


func _use_season(s: Season) -> void:
	season = s
	run = s.run
	run.reputation_threshold = reputation_threshold


## Between duels: end screens, level-up picks, then the forced fight or the hub.
func _season_loop() -> void:
	Audio.play_music("deck")
	match season.status:
		"won":
			season_director.delete_save()
			await _choose("Champion of Market Street!", [{kind = "boss", name = "New run", lines = _summary()}],
					"THE GRAND PLATE")
			_begin_calendar()
			return
		"over":
			season_director.delete_save()
			await _choose("Run over", [{kind = "", icon = "taunt", name = "New run", lines = _summary()}],
					"KNOCKED OUT IN ROUND %d" % season.champ_round)
			_begin_calendar()
			return
	while season.pending_level_ups > 0:
		await _level_up()
	season_director.save()
	var forced := season.forced_fight()
	if not forced.is_empty():
		var tutorial: bool = forced.kind == "tutorial"
		var e := GameDB.enemy(forced.enemy)
		var lines := _rival_lines(forced)
		lines.insert(0, "Your first duel at The Grand Plate." if tutorial
				else "Confidence %d/%d" % [run.confidence, run.max_confidence])
		await _choose("The Grand Plate opens" if tutorial else "Round %d of 5" % season.champ_round,
				[{kind = "boss" if forced.enemy == season.boss else ("elite" if forced.enemy == season.elite else "duel"),
				name = "Fight %s" % e.name, lines = lines}],
				"DAY 1" if tutorial else "CHAMPIONSHIP DAY")
		_fight(forced)
		return
	_hub()


## Start a fight: the save marks it in progress first (GDD §5.9).
func _fight(fight: Dictionary) -> void:
	season.begin_fight(fight)
	season_director.save()
	enemy_id = fight.enemy
	_start_duel()


## The hub (GDD §5.2): Arena, Market, Bookshop, Practice Kitchen and the Championship poster.
func _hub() -> void:
	var left := season.days_to_championship()
	var title := "Tomorrow is the Championship. Last chance to shop." if left == 1 \
			else "Championship in %d days" % left
	var b := GameDB.enemy(season.boss)
	var poster := PackedStringArray(["Champion: %s" % b.name, "Specialty: %s" % RecipeDef.cuisine_name(b.specialty),
			"Weakness: %s" % _weakness_text(b)])
	var pick := await _choose(title, [
		{kind = "duel", name = "The Grand Plate", lines = PackedStringArray(["Pick today's duel.", "The day ends after it."])},
		{kind = "shop", name = "Market", lines = PackedStringArray(["Cards and Kitchen Tools."])},
		{kind = "book", name = "Bookshop", lines = PackedStringArray(["Recipe Books and Rival Notes."])},
		{kind = "practice", name = "Practice Kitchen", lines = PackedStringArray(["Remove a card from your deck."])},
		{kind = "boss", name = "Championship", lines = poster},
	], "DAY %d  ·  MARKET STREET" % season.day)
	match pick:
		0:
			if await _arena():
				return
		1:
			await _market()
		2:
			await _bookshop()
		3:
			await _practice_kitchen()
	_hub()


## Today's three duels (GDD §5.3). True when a duel started, false on Back.
func _arena() -> bool:
	var offers := season.arena_offers()
	var cards: Array[Dictionary] = []
	for o in offers:
		var e := GameDB.enemy(o.enemy)
		var lines := _rival_lines(o)
		lines.insert(0, o.tier.to_upper())
		lines.append("Win: +%d Tips, +%d XP" % [season.reward_tips(o), season.reward_xp(o)])
		cards.append({kind = "duel", name = "%s  ·  Lv %d" % [e.name, o.level], lines = lines})
	var pick := await _choose("Pick today's duel", cards, "THE GRAND PLATE", true)
	if pick < 0:
		return false
	_fight(offers[pick])
	return true


func _rival_lines(fight: Dictionary) -> PackedStringArray:
	var e := GameDB.enemy(fight.enemy)
	return PackedStringArray([e.title, "Specialty: %s" % RecipeDef.cuisine_name(e.specialty),
			"Weakness: %s" % _weakness_text(e)])


func _weakness_text(e: EnemyDef) -> String:
	var known := almanac_keeper.almanac.knows_weakness(e.id, e.weakness) or season.scouted.has(e.id)
	return RecipeDef.cuisine_name(e.weakness) if known else "???"


## After a calendar duel: results, card reward, then back to the loop.
func _after_calendar_duel() -> void:
	var won := duel.phase == "won"
	var enemy := duel.enemy_def
	var res := season.settle(duel)
	await _choose("Victory" if won else "Defeat", [{kind = "duel" if won else "", icon = "tips",
			name = "Continue", lines = _result_lines(res)}],
			("APIS BEATS %s" if won else "%s WINS") % enemy.name.to_upper())
	if res.card_reward:
		var offer := season.card_offer(enemy)
		var shown: Array[Dictionary] = []
		for o in offer:
			almanac_keeper.almanac.discover_card(o.card.id)
			shown.append({card = o.card, ribbon = "From %s's kitchen" % enemy.name if o.kitchen else ""})
		var i := await ui.course_path().choose_card("REWARD", "Pick a card for your deck", shown, _strip(), _run_info())
		if i >= 0:
			run.add_card(offer[i].card)
	_season_loop()


func _result_lines(res: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if res.get("tips", 0) > 0:
		out.append("+%d Tips" % res.tips)
	if res.get("lost_tips", 0) > 0:
		out.append("−%d Tips (lost duel)" % res.lost_tips)
	out.append("+%d XP  ·  %d / %d to level %d" % [res.get("xp", 0), season.xp, season.xp_for_next(), season.level + 1])
	if res.get("level_ups", 0) > 0:
		out.append("LEVEL UP! You are level %d." % season.level)
	if res.get("healed", 0) > 0:
		out.append("+%d Confidence before the next round" % res.healed)
	return out


## Level-up (GDD §5.5): +max Confidence already applied, now pick 1 of 3 run modifiers.
func _level_up() -> void:
	var offer := season.level_up_offer()
	var cards: Array[Dictionary] = []
	for m in offer:
		cards.append({kind = "tool", icon = m.icon, name = m.name,
				lines = PackedStringArray([m.text, "Active from turn 1 of every duel this run."])})
	var lvl := season.level - season.pending_level_ups + 1
	var extra := ""
	if lvl == season.draw_level:
		extra = "  ·  +1 card drawn per turn"
	elif lvl == season.heat_level:
		extra = "  ·  +1 Heat per turn"
	var pick := await _choose("Level %d! +%d max Confidence%s" % [lvl, season.level_confidence, extra], cards,
			"LEVEL UP", true)
	season.take_level_up(offer[pick].id if pick >= 0 else "")


## Market (GDD §5.6): today's cards, then Kitchen Tools.
func _market() -> void:
	while true:
		var pick := await _choose("Market  ·  %d Tips" % run.tips, [
			{kind = "shop", name = "Cards", lines = PackedStringArray(["%d on the counter today." % season.market_cards])},
			{kind = "tool", name = "Kitchen Tools", lines = PackedStringArray(["%d Tips each." % season.tool_price,
					"%d for sale." % season.tools_for_sale().size()]), enabled = not season.tools_for_sale().is_empty()},
		], "MARKET", true)
		match pick:
			0:
				await _market_cards()
			1:
				await _market_tools()
			_:
				return


func _market_cards() -> void:
	while true:
		var stock := season.market_stock()
		var shown: Array[Dictionary] = []
		for o in stock:
			almanac_keeper.almanac.discover_card(o.card.id)
			var label := "SOLD" if o.sold else "%d Tips" % o.price
			if not o.sold and not run.can_afford(o.price):
				label += "  (not enough)"
			shown.append({card = o.card, ribbon = label})
		var i := await ui.course_path().choose_card("MARKET  ·  %d TIPS" % run.tips, "Buy a card (Skip = back)",
				shown, _strip(), _run_info())
		if i < 0:
			return
		season.buy_card(i)


func _market_tools() -> void:
	var tools := season.tools_for_sale()
	var cards: Array[Dictionary] = []
	for t in tools:
		cards.append({kind = "tool", icon = t.icon, name = t.name, enabled = run.can_afford(season.tool_price),
				lines = PackedStringArray([t.describe(), "%d Tips" % season.tool_price])})
	var pick := await _choose("Kitchen Tools  ·  %d Tips" % run.tips, cards, "MARKET", true)
	if pick >= 0:
		season.buy_tool(tools[pick].id)


## Bookshop: Recipe Books (one on sale) and Rival Notes (GDD §5.4, §5.7).
func _bookshop() -> void:
	while true:
		var books := season.books_for_sale()
		var notes := season.notes_for_sale()
		var cards: Array[Dictionary] = []
		for o in books:
			var names := PackedStringArray()
			for r in o.book.recipes:
				names.append(r.name)
			cards.append({kind = "book", name = o.book.name, enabled = run.can_afford(o.price),
					lines = PackedStringArray(["Recipes: " + ", ".join(names),
					("ON SALE: %d Tips" if o.sale else "%d Tips") % o.price])})
		for id in notes:
			var e := GameDB.enemy(id)
			cards.append({kind = "boss" if id == season.boss else "elite", icon = "taunt", name = "Rival Notes: %s" % e.name,
					enabled = run.can_afford(season.notes_price),
					lines = PackedStringArray(["Reveals %s's weakness." % e.name, "%d Tips" % season.notes_price])})
		if cards.is_empty():
			cards.append({kind = "", name = "Sold out", enabled = false, lines = PackedStringArray(["Come back later."])})
		var pick := await _choose("Bookshop  ·  %d Tips" % run.tips, cards, "BOOKSHOP", true)
		if pick < 0:
			return
		if pick < books.size():
			season.buy_book(books[pick].book.id)
		elif pick - books.size() < notes.size():
			var id := notes[pick - books.size()]
			if season.buy_notes(id):
				var e := GameDB.enemy(id)
				almanac_keeper.almanac.reveal_weakness(id, e.weakness)
				if e.weakness_phase2 != RecipeDef.HOME:
					almanac_keeper.almanac.reveal_weakness(id, e.weakness_phase2)


## Practice Kitchen (GDD §5.8): paid card removal, once per day. Upgrade / Master come later.
func _practice_kitchen() -> void:
	var can := season.can_remove_today() and run.can_afford(season.removal_cost())
	var pick := await _choose("Practice Kitchen  ·  %d Tips" % run.tips, [
		{kind = "practice", name = "Remove a card", enabled = can, lines = PackedStringArray([
			"%d Tips" % season.removal_cost(), "Once per day." if season.can_remove_today() else "Done for today."])},
		{name = "Upgrade a card", lines = PackedStringArray(["Coming soon"]), enabled = false},
		{name = "Master a Recipe", lines = PackedStringArray(["Coming soon"]), enabled = false},
	], "PRACTICE KITCHEN", true)
	if pick != 0:
		return
	var unique: Array[CardDef] = []
	for c in run.deck:
		if not unique.has(c):
			unique.append(c)
	var shown: Array[Dictionary] = []
	for c in unique:
		shown.append({card = c, ribbon = "×%d" % run.count_card(c)})
	var view := ui.course_path()
	var scale := view.reward_card_scale
	view.reward_card_scale = minf(scale, 9.0 / maxf(unique.size(), 6.0))
	var i := await view.choose_card("PRACTICE KITCHEN", "Remove which card? (%d Tips)" % season.removal_cost(),
			shown, _strip(), _run_info())
	view.reward_card_scale = scale
	if i >= 0:
		season.remove_card(unique[i])


## Progress strip: one node per day, the last one the Championship.
func _season_strip() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var last := season.championship_day()
	for d in range(1, last + 1):
		var state := "done" if d < season.day else ("current" if d == season.day else "locked")
		out.append({kind = "boss" if d == last else "duel", state = state})
	return out


func _season_info() -> String:
	var rep := run.reputation()
	return "Day %d  ·  Level %d (%d/%d XP)  ·  Tips %d  ·  Confidence %d/%d  ·  Deck %d  ·  Known for: %s" % [
			season.day, season.level, season.xp, season.xp_for_next(), run.tips, run.confidence,
			run.max_confidence, run.deck.size(), RecipeDef.cuisine_name(rep) if rep != "" else "nothing yet"]


func _summary() -> PackedStringArray:
	return PackedStringArray(["Days: %d  ·  Wins %d, losses %d" % [season.day, season.wins, season.losses],
			"Level %d  ·  %d Tips earned" % [season.level, season.tips_earned],
			"Championship round reached: %d of 5" % mini(season.champ_round, 5) if season.champ_round > 0
			else "Did not reach the Championship"])
