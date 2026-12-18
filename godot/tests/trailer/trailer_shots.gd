extends "res://tests/gameplay_demo.gd"
## Records one staged shot of the trailer from the real game (the rules, UI and FX are the shipped ones;
## only the cards on the table are dealt by hand). tools/trailer/make_trailer.sh records every shot and cuts
## them together. Music is muted (the edit lays its own), sounds are kept. `MARK <name> <seconds>` lines in
## the output are the cut points.
## Record one shot (needs a window):
##   godot --path godot --resolution 1920x1080 --fixed-fps 60 --write-movie <out.avi> \
##       --script res://tests/trailer/trailer_shots.gd -- <shot>

const SHOTS: PackedStringArray = ["serve", "stack", "burn", "flow", "signature", "town", "market", "vs"]

var _uid := 70000


## Stings that are short melodies (checked on their spectrum): muted in every trailer recording.
## Impacts (KO finish, Signature boom, VS slam, hits, cards, chops, bell) stay.
const TRAILER_MUTED: PackedStringArray = [
	"round_start", "round_won", "signature", "perfect_serve", "flow_offer", "lose_sting", "boss", "stack_note",
	"buff", "debuff", "weak_hit",
]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var shot := args[0] if args.size() > 0 else ""
	if not shot in SHOTS:
		printerr("Pick a shot: ", ", ".join(SHOTS))
		quit(1)
		return
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("AlmanacKeeper").persist = false
	main.get_node("SeasonDirector").persist = false
	main.get_node("SeasonDirector").run_seed = 5
	main.get_node("GauntletDirector").persist = false
	main.get_node("GauntletDirector").run_seed = 9
	main.get_node("Coach").enabled = false
	main.use_course = shot in ["town", "market"]
	main.dev_deck = not main.use_course
	root.add_child(main)
	ui = main.get_node("DuelUI")
	_make_cursor()
	cursor.visible = false
	# The player's own volume settings do not matter here.
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"SFX"), false)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"SFX"), 0.0)
	# Only the edit's song is musical: in-game songs (Music bus) and the stings that are melodies stay out.
	var audio := root.get_node("Audio")
	audio.muted_keys = TRAILER_MUTED
	# The game re-applies the player's volumes when its menus load (pause menu): keep Music muted every frame.
	process_frame.connect(func() -> void: AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true))
	audio.sound_played.connect(func(k: String) -> void: print("SND %s %.3f" % [k, get_frame() / 60.0]))
	await _wait(0.5)
	await call("_shot_" + shot)
	_mark("end")
	quit()


# ================================================================ shots

## The hook: seven cards, three dishes, two Links, and every card strikes.
func _shot_serve() -> void:
	await _duel("elodie", 12.0)
	await _set_table(["bread", "beef", "tomato", "bread", "butter", "egg", "onion"], ["garlic", "rice", "chicken"])
	await _ring("serve")
	await _wait(8.0)


## Dragging a Sandwich, then Toast on top of it.
func _shot_stack() -> void:
	await _duel("rosa", 12.0)
	await _set_table([], ["bread", "beef", "tomato", "bread", "butter"])
	cursor.visible = true
	cursor.position = Vector2(1200, 760)
	await _wait(0.3)
	_mark("stack")
	for id in ["bread", "beef", "tomato", "bread", "butter"]:
		var v := _hand_card(id)
		_mark("drag_%s%d" % [id, main.duel.stack(0).size() + 1])
		await _quick_drag(_card_point(v), ui.get_node("%Counter").get_global_rect().get_center())
		await _wait(0.12)
	_mark("stacked")
	await _wait(1.5)


## One card too many, then End Turn while On Fire.
func _shot_burn() -> void:
	await _duel("marco", 12.0)
	await _set_table(["egg", "rice", "soySauce", "bread", "beef"], ["tomato", "bread", "chili", "butter"])
	var k: Kitchen = main.duel.kitchen("player")
	k.overcook = 10
	main.duel.changed.emit()
	cursor.visible = true
	cursor.position = Vector2(1100, 700)
	await _wait(0.5)
	_mark("burn")
	for id in ["tomato", "bread"]:
		await _quick_drag(_card_point(_hand_card(id)), ui.get_node("%Counter").get_global_rect().get_center())
		await _wait(0.3)
	_mark("on_fire")
	await _wait(0.9)
	await _click(ui.get_node("%EndTurn").get_global_rect().get_center(), 0.3)
	_mark("burned")
	await _wait(2.5)


## A Chef's Flow pick after a Serve.
func _shot_flow() -> void:
	await _duel("tony", 12.0)
	var choices: Array[ModifierDef] = []
	for id in ["encore", "plating_pro", "hot_pan"]:
		for m: ModifierDef in GameDB.all("modifiers"):
			if m.id == id:
				choices.append(m)
	if choices.size() < 3:
		printerr("modifier ids: ", GameDB.all("modifiers").map(func(m: ModifierDef) -> String: return m.id))
		choices.assign(GameDB.all("modifiers").slice(0, 3))
	main.duel.kitchen("player").offer = choices
	_mark("flow")
	ui.show_flow_pick(choices)
	await _wait(0.5)
	cursor.visible = true
	cursor.position = Vector2(1300, 900)
	var cards := ui.get_node("%FlowChoices").get_children()
	await _click((cards[0] as Control).get_global_rect().get_center(), 0.5)
	_mark("picked")
	await _wait(1.5)


## Signature Dish on the boss: the cut-in, the finishing blow and YOU WIN.
func _shot_signature() -> void:
	await _duel("bruno", 4.5)
	await _set_table(["egg", "rice", "soySauce", "bread", "beef", "tomato", "bread"], ["butter"])
	var d: Duel = main.duel
	d.enemy.confidence = 330
	d._add_hype(100, "player")
	d.changed.emit()
	await _wait(0.8)
	_mark("signature")
	cursor.visible = true
	cursor.position = Vector2(1200, 700)
	for v: CardView in ui._views:
		if v.card.def.special == "signature":
			await _quick_drag(_card_point(v), Vector2(960, 330))
			break
	_mark("armed")
	await _wait(0.5)
	cursor.visible = false
	await _ring("sig_serve")
	d.signature_served.connect(func(_s: String, _n: String) -> void: _mark("cutin"), CONNECT_ONE_SHOT)
	await _real_wait(13.0)


## Every place between duels, a few seconds each.
func _shot_town() -> void:
	var town: TownView = main.get_node("Town")
	await _wait(1.2)
	_mark("title")
	town.press("new")
	await _wait(0.8)
	_mark("kitchens")
	await _wait(1.5)
	town.press("diner")
	await _wait(0.8)
	var s: Season = main.season
	town.season = s
	s.run.tips = 640
	await _screen("hub", func() -> void: town.hub())
	await _screen("board", func() -> void: town.board(s.arena_offers()))
	await _screen("market", func() -> void: town.market())
	await _screen("books", func() -> void: town.bookshop())
	await _screen("level", func() -> void: town.level_up(2, s.level_up_offer(), ""))
	var shown: Array[Dictionary] = []
	for o in s.card_offer(GameDB.enemy("tony")):
		shown.append({card = o.card, ribbon = "From Tony's kitchen" if o.kitchen else ""})
	await _screen("pick", func() -> void: town.pick_card("Pick a card", "Add one to your deck, or skip", shown))
	await _screen("poster", func() -> void: town.poster())
	await _screen("bracket", func() -> void: town.bracket(s.championship_rounds(), 1))
	var gd: GauntletDirector = main.get_node("GauntletDirector")
	var g := gd.start(RunState.start_kitchen("grill", 100))
	main.season = g
	town.season = g
	await _screen("ante", func() -> void: town.ante(g))
	await _screen("champion", func() -> void: town.end_screen(true, PackedStringArray(["All three Head Chefs beaten"])))


## Shopping in a real run: two cards and a Kitchen Tool fly to the deck.
func _shot_market() -> void:
	var town: TownView = main.get_node("Town")
	await _wait(1.0)
	town.press("gauntlet")
	await _wait(0.8)
	town.press("grill")
	await _wait(0.8)
	var g := main.season as Gauntlet
	g.run.tips = 640
	town.press("back")
	await _wait(0.8)
	town.press("market")
	await _wait(1.6)
	_mark("buy")
	for id in ["card:0", "card:3", "tool:" + g.tools_for_sale()[0].id]:
		town.press(id)
		await _wait(0.62)
	await _wait(1.5)


## VS screens, one per rival.
func _shot_vs() -> void:
	ui.get_node("%Cookbook").hide()
	ui.hud_root().modulate.a = 0.0
	var vs: VsIntro = ui.vs_intro()
	for id in ["rosa", "marco", "elodie", "bruno"]:
		vs.caption = "THE GRAND PLATE"
		_mark("vs_" + id)
		await vs.play(GameDB.enemy(id))
		await _wait(0.2)


# ================================================================ staging

func _mark(what: String) -> void:
	print("MARK %s %.3f music_muted=%s" % [what, get_frame() / 60.0, AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music"))])


func _screen(what: String, open: Callable) -> void:
	open.call()
	await _wait(0.2)
	_mark(what)
	await _wait(2.3)


## Into the player's first turn against `enemy`, past the book, the VS screen and the countdown.
func _duel(enemy: String, hp: float) -> void:
	main.enemy_id = enemy
	main.rival_hp_mult = hp
	main.intent_chance = 0.0
	ui.show_vs = false
	if main.duel == null:
		ui.get_node("%StartButton").pressed.emit()
	await _wait(0.3)
	while main.duel == null or ui._locked():
		await _real_wait(0.1)
	main.duel.confidence_lost.connect(func(who: String, n: int, _s: String) -> void: _mark("hit_%s_%d" % [who, n]))
	main.duel.duel_ended.connect(func(_w: String) -> void: _mark("over"))
	await _wait(0.5)


## Deals the Counter and the hand.
func _set_table(counter: Array, hand: Array) -> void:
	var d: Duel = main.duel
	var k := d.kitchen("player")
	k.hand.clear()
	for id: String in hand:
		k.hand.append(_card(id))
	d.stack(0).clear()
	for id: String in counter:
		d.stack(0).append(_card(id))
	k.overcook = counter.size()
	# The rival is cooking too: face-down cards on both of their stations.
	for i in 2:
		for id: String in [["flour", "egg", "milk"], ["butter", "sugar"]][i]:
			d.stack(i, "enemy").append(_card(id))
	d.changed.emit()
	await _wait(0.8)
	print("SCORE ", d.combo_score().hit)


func _card(id: String) -> CardInstance:
	_uid += 1
	return CardInstance.new(_uid, GameDB.card(id))


func _hand_card(id: String) -> CardView:
	for v: CardView in ui._views:
		if v.card.def.id == id:
			return v
	return null


func _ring(what: String) -> void:
	_mark(what)
	ui.serve_button(0).pressed.emit()


func _quick_drag(from: Vector2, to: Vector2) -> void:
	await _glide(from, 0.14)
	await _button(from, true)
	await _glide(to, 0.2)
	await _button(to, false)
