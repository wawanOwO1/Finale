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
@export_group("Balance (check with tests/combo_balance.gd)")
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
@export_group("Combo Stack (GDD §4.3–4.9)")
## Apis cooks on one Counter scored Base × Mult. Off = the old two stations (v0.9-two-stations).
@export var combo_stack := true
## Rival Confidence × this outside the calendar (single duel, Course). The calendar uses the
## SeasonDirector's per-tier HP instead.
@export_range(0.5, 30.0, 0.5) var rival_hp_mult := 4.5
## Overcook at which the Counter is On Fire (End Turn burns it).
@export_range(4, 30) var overcook_cap := Duel.OVERCOOK_CAP
## Overcook added at turn start while the Counter holds cards.
@export_range(0, 6) var hold_overcook := Duel.HOLD_OVERCOOK
## Confidence lost when the Counter burns.
@export_range(0, 30) var burn_penalty := Duel.BURN_PENALTY
## Cards a Knock intent removes from the top of the Counter.
@export_range(0, 6) var knock_cards := Duel.KNOCK_CARDS
## Overcook a Splash intent adds.
@export_range(0, 10) var splash_overcook := Duel.SPLASH_OVERCOOK
## Chance per rival turn to telegraph a disruption, and the chance once the Counter is long.
@export_range(0.0, 1.0, 0.05) var intent_chance := Duel.INTENT_CHANCE
@export_range(0.0, 1.0, 0.05) var intent_greedy_chance := Duel.INTENT_GREEDY_CHANCE
## Counter cards from which the greedy chance applies.
@export_range(1, 12) var intent_greedy_at := Duel.INTENT_GREEDY_AT
@export_group("")
## Run (RunState): after a win the next duel starts with the Confidence you have left.
## Off = every duel starts at full Confidence (handy for replaying one matchup).
@export var carry_confidence := true
## Seconds the victory / lose song takes to fade into the menu song after Continue.
@export_range(0.1, 3.0, 0.1) var result_music_fade := 0.8
## Vertical resolution of the 3D view when the pixel filter is on.
@export var pixel_height := 270
## The pixel filter is always on for players (no toggle). Only the 3D view; the HUD stays sharp.
## Off is for test screenshots only (chef_drive).
@export var pixel_on_start := true
@export_group("Focus Mode")
## Focus Mode (art/focus_mockup): no 3D chefs, no rival trays, and the floating
## numbers on the HUD portraits, so only cards, stations and statuses compete for the eye.
## Off = both chefs on the 3D stage.
@export var focus_mode := true
@export_group("")
## Color of the duel's tablecloth, for the wipe into a duel (the cloth itself: Backdrop and DuelBackdrop).
@export var duel_cloth := Color(0.141, 0.255, 0.247)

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
## The Gauntlet (GDD §5.11): its tuning and records.
@onready var gauntlet_director: GauntletDirector = $GauntletDirector
## The screens between duels: hub, Arena, shops (GDD §5.2).
@onready var town: TownView = $Town
## The tablecloth that covers every change of screen (GDD §7).
@onready var wipe: ScreenWipe = $Wipe
## Volume and the way back to the title (GDD §7).
@onready var pause_menu: PauseMenu = $PauseMenu
## Contextual tips, each shown once (GDD §7); texts and save in coach.gd.
@onready var coach: Coach = $Coach
## OpenGame page: og.ready and the achievements (GDD §9).
@onready var opengame_host: OpenGameHost = $OpenGameHost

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
	opengame_host.watch_almanac(almanac_keeper.almanac)
	director.rival_acted.connect(func(_a: Dictionary) -> void: stage.act("rival"))
	_apply_focus()
	town.wipe = wipe
	pause_menu.in_duel = func() -> bool: return not town.visible
	pause_menu.quit_note = _quit_note
	pause_menu.quit_pressed.connect(_to_title)
	if use_course and calendar:
		wipe.cover_now(town.cloth.Title)
		_begin_calendar()
	elif use_course:
		_begin_run()
	else:
		_start_duel()


## What "Main menu" costs right now ("" = already there).
func _quit_note() -> String:
	if not (use_course and calendar) or season == null:
		return ""
	if season.status != "playing":
		return "This run is over."
	if season is Gauntlet:
		return "A Gauntlet is not saved: leaving ends this run."
	if not town.visible and not duel.over():
		return "Your run is saved, but this duel counts as a loss."
	return "Your run is saved. Continue it from the title."


## Back to the title: the whole scene starts over, so nothing of the old run is left waiting.
func _to_title() -> void:
	wipe.cross(func() -> void:
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().reload_current_scene(), town.cloth.Title, true)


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
	ui.focus_mode = focus_mode
	# No chef to cut to: the Signature plays its short version (no close-up).
	signature_cutscene.closeup = not focus_mode


func _process(_delta: float) -> void:
	# HUD blocks that follow the 3D stage (rival HUD, Prep Board, floating numbers).
	ui.anchors = {
		rival = _screen(stage.rival_intent_anchor),
		player = _screen(stage.player_anchor),
		board = _screen(stage.board_anchor),
		rival_stations = _screen(stage.rival_stations_anchor),
	}


## A new run: the Inspector's deck / books / Confidence until the Course Path picks them.
func _new_run(kitchen := "") -> void:
	if kitchen != "" and not dev_deck:
		run = RunState.start_kitchen(kitchen, player_confidence)
	else:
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
	# The victory / lose song fades under the menu song at once, not after the rewards and the shops.
	Audio.play_music("menu", result_music_fade)
	if not use_course:
		_start_duel()
		return
	if season is Gauntlet:
		_after_gauntlet_duel()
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
	Audio.play_music("menu")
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
	Audio.play_music("menu")
	# A run goes straight into the duel: the Menu Board shows the dishes, the Almanac keeps the book.
	if not (use_course and calendar):
		await ui.show_cookbook(recipes)
	ui.round_number = round_number
	var enemy := GameDB.enemy(enemy_id)
	var opts := {hype = start_hype, player_flow = player_flow,
			weakness_bonus = weakness_bonus, specialty_penalty = specialty_penalty,
			weakness_hype = weakness_hype, stumped_heat = stumped_heat, rival_pressure = rival_pressure}
	if combo_stack:
		opts.merge({combo = true, rival_hp_mult = rival_hp_mult, overcook_cap = overcook_cap,
				hold_overcook = hold_overcook, burn_penalty = burn_penalty, knock_cards = knock_cards,
				splash_overcook = splash_overcook, intent_chance = intent_chance,
				intent_greedy_chance = intent_greedy_chance, intent_greedy_at = intent_greedy_at}, true)
	if use_course and calendar:
		# The calendar scales rival HP per tier itself (Season.tier_hp).
		opts.rival_hp_mult = 1.0
		# The rival scaled to the fight's level, plus Apis's level stats and run modifiers (GDD §5.5).
		var r := season.rival(season.current)
		enemy = r.enemy
		opts.merge(season.duel_opts(r), true)
		season.adjust_opts(opts)
		ui.loss_ends_run = season.loss_ends_run()
		ui.show_vs = season.has_vs_intro()
		ui.teach_order = season.current.get("kind") == "tutorial"
	duel = run.new_duel(enemy, opts)
	# Visuals listen to the duel's signals; the duel never knows about them (GDD §9).
	duel.changed.connect(_sync_plate)
	duel.confidence_lost.connect(func(target: String, _amount: int, _source: String) -> void:
		stage.hit("rival" if target == "enemy" else "player"))
	_bind_chefs()
	almanac_keeper.watch(duel)
	opengame_host.watch(duel)
	ui.bind(duel)
	coach.set_rules(_coach_duel_rules() if duel.combo() else [] as Array[Dictionary])
	duel.duel_ended.connect(func(_w: String) -> void: coach.clear_rules())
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


# ================================================================ calendar run (GDD §5)
# Every place in town is its own screen (TownView, scenes/ui/town/town.tscn).

## Last day whose day card was shown (a new day opens on its card).
var _shown_day := 0


func _begin_calendar() -> void:
	ui.run_mode = true
	season = null
	_shown_day = 0
	Audio.play_music("menu")
	var saved := season_director.load_saved() if season_director.has_save() else null
	town.season = saved
	town.almanac = almanac_keeper.almanac
	town.coach = coach
	var choice := await town.title(saved, GauntletDirector.best_text(gauntlet_director.records()))
	if choice == "continue":
		_use_season(saved)
		if season.duel_in_progress:
			var rival := season.enemy_def(season.current) if not season.current.is_empty() else GameDB.enemy(season.tutorial_enemy)
			var res := season.forfeit()
			await town.results(false, rival.name, res)
			town.toast("The duel was abandoned: it counts as a loss")
		_season_loop()
		return
	# A new run picks its kitchen first (GDD §5.12); the door goes back to the title.
	var kitchen := await town.kitchens(GameDB.starter_kitchens())
	if kitchen == "":
		_begin_calendar()
		return
	_new_run(kitchen)
	if choice == "gauntlet":
		_use_season(gauntlet_director.start(run))
		_gauntlet_loop()
		return
	season_director.delete_save()
	_use_season(season_director.start(run))
	_season_loop()


func _use_season(s: Season) -> void:
	season = s
	run = s.run
	run.reputation_threshold = reputation_threshold
	town.season = s
	town.almanac = almanac_keeper.almanac
	town.coach = coach


## Between duels: end screens, level-up picks, the day card, then the forced fight or the hub.
func _season_loop() -> void:
	Audio.play_music("menu")
	match season.status:
		"won", "over":
			season_director.delete_save()
			if season.status == "won":
				opengame_host.unlock("championship")
			await town.end_screen(season.status == "won", _summary())
			_begin_calendar()
			return
	while season.pending_level_ups > 0:
		await _level_up()
	season_director.save()
	if season.day != _shown_day:
		_shown_day = season.day
		await town.day_card(season.day)
	var forced := season.forced_fight()
	if forced.is_empty():
		_hub()
		return
	if forced.kind == "championship":
		# Championship day: the lobby, then the bracket before every round (GDD §5.4).
		if season.champ_round == 1:
			_coach_town("championship")
			while await town.lobby() != "championship":
				pass
		await town.bracket(season.championship_rounds(), season.champ_round)
	_fight(forced)


## Start a fight: the save marks it in progress first (GDD §5.9).
func _fight(fight: Dictionary) -> void:
	season.begin_fight(fight)
	if not season is Gauntlet:
		season_director.save()
	enemy_id = season.stand_in(fight)
	ui.vs_intro().next_look = season.look(fight)
	ui.vs_intro().caption = season.vs_caption()
	ui.vs_intro().player_title = "LEVEL %d · %d HP" % [season.level, run.max_confidence]
	wipe.cross(func() -> void:
		town.close()
		_start_duel(), duel_cloth)


## The hub (GDD §5.2): one button per place, Back brings you here again.
func _hub() -> void:
	while true:
		_coach_town("hub")
		match await town.hub():
			"arena":
				if await _arena():
					return
			"market":
				_coach_town("market")
				await town.market()
			"books":
				_coach_town("books")
				await town.bookshop()
			"practice":
				_coach_town("practice")
				await town.practice()
			"board":
				await town.poster()
			"almanac":
				await _almanac()


## The Almanac over the hub.
func _almanac() -> void:
	ui.open_almanac()
	await (ui.get_node("%Almanac") as AlmanacView).closed


## The duel board: pick one of today's rivals, straight into the duel. True when a duel started.
func _arena() -> bool:
	var offers := season.arena_offers()
	_coach_town("board")
	var pick := await town.board(offers)
	if pick < 0:
		return false
	_fight(offers[pick])
	return true


## After a calendar duel: results, card reward, then back to the loop.
func _after_calendar_duel() -> void:
	var won := duel.phase == "won"
	var enemy := duel.enemy_def
	var res := season.settle(duel)
	season_director.save()  # leaving from here on keeps the result
	await town.results(won, enemy.name, res)
	if not won and res.get("lost_tips", 0) > 0:
		await coach.modal("loss")
	if res.card_picks > 0:
		_coach_town("card_pick")
	for p in res.card_picks:
		var offer := season.card_offer(enemy, res.tier, p)
		var shown: Array[Dictionary] = []
		for o in offer:
			almanac_keeper.almanac.discover_card(o.card.id)
			shown.append({card = o.card, ribbon = "From %s's kitchen" % enemy.name if o.kitchen else ""})
		var title := "Pick a card" if res.card_picks == 1 else "Pick a card (%d of %d)" % [p + 1, res.card_picks]
		var i := await town.pick_card(title, "Add one to your deck  ·  Skip = keep your deck as it is", shown)
		if i >= 0:
			run.add_card(offer[i].card)
	_season_loop()


## Level-up (GDD §5.5): +max Confidence already applied, now pick 1 of 3 run modifiers.
func _level_up() -> void:
	_coach_town("level_up")
	var offer := season.level_up_offer()
	var lvl := season.level - season.pending_level_ups + 1
	var extra := ""
	if lvl == season.draw_level:
		extra = "  ·  +1 card drawn per turn"
	elif lvl == season.heat_level:
		extra = "  ·  +1 Heat per turn"
	var pick := await town.level_up(lvl, offer, extra)
	season.take_level_up(offer[pick].id if pick >= 0 else "")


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


# ================================================================ Gauntlet (GDD §5.11, GAUNTLET.md)
# Kitchen pick → Ante screen → duel → results, card pick, level-up → the hub (shops) → Ante screen.

## Between tables: level-up picks, then the Ante screen (Fight / Skip / the hub).
func _gauntlet_loop() -> void:
	Audio.play_music("menu")
	var g := season as Gauntlet
	if g.status != "playing":
		var rec := gauntlet_director.record(g)
		if g.status == "won":
			opengame_host.unlock("gauntlet_clear")
		await town.end_screen(g.status == "won", _gauntlet_summary(g, rec))
		_begin_calendar()
		return
	while g.pending_level_ups > 0:
		await _level_up()
	while true:
		_coach_town("gauntlet")
		match await town.ante(g):
			"fight":
				_fight(g.current_table())
				return
			"skip":
				var tag := g.skip()
				if tag == "":
					continue
				town.toast("%s: %s" % [Gauntlet.TAGS[tag][0], Gauntlet.tag_text(tag, g)])
				if tag == "pantry":
					await _pick_cards(g.pantry_offer(), "Secret Pantry",
							"Pick a card for your deck  ·  Skip = keep your deck as it is", null)
			"back":
				await _gauntlet_hub()


## After a table: results, card picks and the level-up, then the hub to shop. A loss or the last
## Head Chef goes straight to the end screen.
func _after_gauntlet_duel() -> void:
	var g := season as Gauntlet
	var won := duel.phase == "won"
	var enemy := duel.enemy_def
	var res := g.settle(duel)
	await town.results(won, enemy.name, res)
	if won and not res.final:
		if res.card_picks > 0:
			_coach_town("card_pick")
		for p in res.card_picks:
			var title := "Pick a card" if res.card_picks == 1 else "Pick a card (%d of %d)" % [p + 1, res.card_picks]
			await _pick_cards(g.card_offer(enemy, res.blind, p), title,
					"Add one to your deck  ·  Skip = keep your deck as it is", enemy)
		while g.pending_level_ups > 0:
			await _level_up()
		_coach_town("gauntlet_shop")
		await _gauntlet_hub()
	_gauntlet_loop()


## A card offer ([{card, kitchen}]) in the picker; the picked card joins the deck.
func _pick_cards(offer: Array[Dictionary], title: String, sub: String, enemy: EnemyDef) -> void:
	var shown: Array[Dictionary] = []
	for o in offer:
		almanac_keeper.almanac.discover_card(o.card.id)
		shown.append({card = o.card, ribbon = "From %s's kitchen" % enemy.name if enemy and o.kitchen else ""})
	var i := await town.pick_card(title, sub, shown)
	if i >= 0:
		run.add_card(offer[i].card)


## The hub between tables: the shops; Next table goes back to the Ante screen.
func _gauntlet_hub() -> void:
	while true:
		match await town.hub():
			"arena", "board":
				return
			"market":
				_coach_town("market")
				await town.market()
			"books":
				_coach_town("books")
				await town.bookshop()
			"practice":
				_coach_town("practice")
				await town.practice()
			"almanac":
				await _almanac()


func _gauntlet_summary(g: Gauntlet, rec: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if g.status == "won":
		out.append("All three Head Chefs beaten  ·  %d wins, %d skipped" % [g.wins, g.skipped])
	else:
		out.append("Out at Ante %d, %s" % [g.ante, Gauntlet.BLIND_NAMES[g.blind()]])
	out.append("Level %d  ·  %d Tips earned  ·  Deck %d cards" % [g.level, g.tips_earned, g.run.deck.size()])
	if rec.new_best:
		out.append("New record!")
	return out


# ================================================================ tips (Coach, GDD §7)

## The duel's tips, in priority order (the first one that applies shows). Taught on Day 1 vs Tony.
func _coach_duel_rules() -> Array[Dictionary]:
	return [
		{key = "on_fire", show = _tip_on_fire, done = _counter_empty, target = _ui_node.bind("%OvercookBox")},
		{key = "signature", show = _tip_signature, done = _signature_armed, target = _ui_node.bind("%Hand")},
		{key = "menu", show = _tip_menu, target = _ui_node.bind("%MenuBoard")},
		{key = "drag", show = _tip_drag, done = _counter_filled, target = _ui_node.bind("%CounterSlab")},
		{key = "score", show = _tip_score, target = _ui_node.bind("%ComboScore")},
		{key = "serve", show = _tip_serve, done = _served, target = _ui_node.bind("%CounterBell")},
		{key = "end_turn", show = _tip_end_turn, done = _not_player_phase, target = _ui_node.bind("%EndTurn")},
		{key = "intent", show = _tip_intent, target = _ui_node.bind("%RivalIntentBubble")},
		{key = "overcook", show = _tip_overcook, target = _ui_node.bind("%OvercookBox")},
		{key = "technique", show = _tip_technique, target = _ui_node.bind("%Hand")},
	]


func _ui_node(path: String) -> Control:
	return ui.get_node(path)


## The player can act right now (their turn, nothing animating, no window open).
func _tip_live() -> bool:
	return duel != null and duel.combo() and duel.phase == "player" and not ui.is_locked()


func _you() -> Kitchen:
	return duel.kitchen("player")


func _tip_menu() -> bool:
	return _tip_live()


func _tip_on_fire() -> bool:
	return _tip_live() and _you().overcook >= duel.overcook_cap


func _tip_signature() -> bool:
	return _tip_live() and _you().hand.any(func(c: CardInstance) -> bool: return c.def.special == "signature")


func _tip_drag() -> bool:
	return _tip_live() and duel.stack(0).is_empty() and not _you().served_this_turn \
			and _you().hand.any(func(c: CardInstance) -> bool: return c.def.is_ingredient())


func _tip_score() -> bool:
	return _tip_live() and not duel.stack(0).is_empty()


func _tip_serve() -> bool:
	return _tip_live() and duel.stack(0).size() >= 2 and _you().fighter.heat >= Duel.SERVE_COST and not _you().served_this_turn


func _tip_end_turn() -> bool:
	return _tip_live() and _you().served_this_turn


func _tip_intent() -> bool:
	return _tip_live() and duel.rival_intent != ""


func _tip_overcook() -> bool:
	return _tip_live() and duel.turn >= 2 and _you().overcook >= 3


func _tip_technique() -> bool:
	return _tip_live() and coach.learned("serve") \
			and _you().hand.any(func(c: CardInstance) -> bool: return not c.def.is_ingredient() and c.def.special != "signature")


func _counter_empty() -> bool:
	return duel == null or duel.stack(0).is_empty()


func _counter_filled() -> bool:
	return duel != null and not duel.stack(0).is_empty()


func _signature_armed() -> bool:
	return duel == null or _you().signature_armed


func _served() -> bool:
	return duel == null or _you().served_this_turn


func _not_player_phase() -> bool:
	return duel == null or duel.phase != "player"


## A town tip over the screen that is about to open (the screen's await starts first, the tip sits on top).
func _coach_town(key: String) -> void:
	await get_tree().process_frame
	if wipe.closing():
		await wipe.covered
	await coach.modal(key)
