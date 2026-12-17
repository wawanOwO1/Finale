extends SceneTree
## UI smoke test with real (simulated) mouse input: opens main.tscn, closes the Recipe Book,
## drags an ingredient onto the Prep Board, drags a technique up, serves, saves screenshots.
## Run (needs a window, not --headless):
##   godot --path godot --resolution 1600x900 --script res://tests/ui_drive.gd -- <out_dir>

var out_dir := ""
var failures := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	# One duel straight away, not the Course Path.
	main.use_course = false
	main.dev_deck = true
	# Tony must survive the 330-damage worked example below with room for a random hand's extra damage
	# (at 8.0 he was left on ~100 and a lucky hand sometimes ended the duel before End Turn).
	main.rival_hp_mult = 11.0
	# Fresh Almanac each run, never the player's own save.
	var keeper: AlmanacKeeper = main.get_node("AlmanacKeeper")
	keeper.save_path = out_dir.path_join("almanac_test.save")
	DirAccess.remove_absolute(keeper.save_path)
	root.add_child(main)
	await _wait(0.6)
	_shot("1_cookbook")
	_crop("1a_cookbook", Rect2(0.2, 0.1, 0.6, 0.6))
	var ui = main.get_node("DuelUI")
	# Almanac from the Recipe Book (GRAND_DESIGN §6.4): always opens before the duel.
	_key(KEY_TAB)
	await _wait(0.3)
	_check("the game keeps 16:9 in any window", root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP)
	_check("Almanac opens from the Recipe Book", ui.get_node("%Almanac").visible and paused)
	_check("your deck is already in it", keeper.almanac.knows_card("bread") and keeper.almanac.knows_recipe("toast"))
	_shot("1b_almanac")
	_key(KEY_TAB)
	await _wait(0.2)
	_check("Tab closes it and unpauses", not ui.get_node("%Almanac").visible and not paused)
	await _click(ui.get_node("%StartButton").get_global_rect().get_center())
	# VS screen (FX_MASTERPLAN.md §6.4) before the countdown.
	var vs: Control = ui.get_node("%VsIntro")
	await _wait(0.8)
	_check("VS screen shows first", vs.visible)
	_shot("2_vs")
	var tv := Time.get_ticks_msec()
	while vs.visible and Time.get_ticks_msec() - tv < 5000:
		await _wait(0.05)
	_check("VS screen ends by itself", not vs.visible)
	await _wait(1.0)
	_check("duel started after clicking the book button", main.duel != null)
	_shot("2_intro_countdown")
	_check("opening hand waits face down during the countdown",
			not ui._views.is_empty() and ui._views.all(func(v: CardView) -> bool: return v.face_down))
	_check("countdown dims the screen", ui._announcer._dim.modulate.a > 0.9)
	await _until(func() -> bool: return ui._announcer.showing == "FIGHT!", 5.0)
	await _wait(0.35)
	_shot("2_intro_fight")
	await _wait(4.0)
	_check("intro announcer finished", not ui._announcer.visible)
	_check("hand flipped face up after FIGHT!", ui._views.all(func(v: CardView) -> bool: return not v.face_down))
	if main.duel == null:
		return _end()
	var duel: Duel = main.duel
	_shot("2_duel")
	_crop("2a_player_hud", Rect2(0, 0.72, 0.4, 0.28))
	_crop("2b_board_rival", Rect2(0.0, 0.0, 1.0, 0.5))

	# Hover the middle card: it should lift.
	var views: Array = ui._views
	var mid: CardView = views[views.size() / 2]
	await _move(mid.get_global_rect().get_center() + Vector2(0, 40))
	await _wait(0.3)
	_check("hovering lifts a card", mid.hovered)
	_shot("3_hover")
	_crop("3a_hover", Rect2(0.25, 0.45, 0.5, 0.55))

	# Combo Stack (GDD §4.3): one Counter, no tickets, a live score and the Overcook meter.
	_check("combo: the Counter, score and Overcook meter show; the tickets are gone",
			duel.combo() and ui.get_node("%Counter").visible and ui.get_node("%ComboScore").visible
			and ui.get_node("%OvercookBox").visible and not ui.get_node("%Ticket1").visible)
	# Drag the first playable ingredient onto the Counter.
	var ing: CardView = null
	for v: CardView in ui._views:
		if v.card.def.is_ingredient() and duel.can_play(v.card.uid).ok:
			ing = v
			break
	if ing:
		var before := duel.stack(0).size()
		await _drag(_card_point(ing), ui.get_node("%Counter").get_global_rect().get_center(), "4_dragging_ingredient")
		await _wait(0.5)
		_check("ingredient dragged onto the Counter lands there (+1 Overcook) [%d -> %d cards, oc %d, %s]" % [
				before, duel.stack(0).size(), duel.kitchen("player").overcook, duel.log_lines[-1] if duel.log_lines.size() else ""],
				duel.stack(0).size() == before + 1 and duel.kitchen("player").overcook == before + 1)
	# Drag a technique up into the play zone.
	var tech: CardView = null
	for v: CardView in ui._views:
		if not v.card.def.is_ingredient() and duel.can_play(v.card.uid).ok:
			tech = v
			break
	if tech:
		var hand_before := duel.hand.size()
		await _drag(_card_point(tech), Vector2(960, 300), "5_dragging_technique")
		await _wait(0.5)
		_check("technique dragged up is played", duel.hand.size() == hand_before - 1)
	# A plain click on a card only shows the hint.
	if ui._views.size() > 0:
		var n := duel.hand.size()
		await _click(_card_point(ui._views[0]))
		await _wait(0.2)
		_check("plain click does not play a card", duel.hand.size() == n)
	# Serve
	# The worked example (GDD §4.5): Sandwich + Toast + Omelette, 2 Links, a Chain, 36 × 13.5.
	duel.stations[0] = _inst(duel, ["bread", "beef", "tomato", "bread", "butter", "egg", "onion"])
	duel.rival_intent = "knock"
	duel.changed.emit()
	await _wait(0.3)
	_shot("5b_counter")
	_crop("5c_counter", Rect2(0.1, 0.35, 0.8, 0.45))
	var dishes_text: String = ui.get_node("%ComboDishes").text
	_check("combo: the dish list names all three dishes (%s)" % dishes_text,
			"Sandwich" in dishes_text and "Toast" in dishes_text and "Omelette" in dishes_text and "2 Links" in dishes_text)
	_check("combo: the score slot reads Base 36 × Mult 13.50 (%s × %s = %s)" % [ui.get_node("%ComboBase").text,
			ui.get_node("%ComboMult").text, ui.get_node("%ComboScoreText").text],
			ui.get_node("%ComboBase").text == "36" and ui.get_node("%ComboMult").text == "13.50")
	_check("combo: Counter marks draw 3 dish brackets and 2 Links", ui.get_node("%CounterMarks").dishes.size() == 3
			and ui.get_node("%CounterMarks").links.size() == 2)
	duel.stations[0] = _inst(duel, ["bread"])
	var real_hand := duel.hand
	duel.hand = _inst(duel, ["butter", "beef", "tomato", "bread", "flour"])
	duel.changed.emit()
	await _wait(0.2)
	var board: MenuBoard = ui.get_node("%MenuBoard")
	var toast := board.entries.filter(func(e: Dictionary) -> bool: return e.recipe.id == "toast")
	_check("Menu Board: Toast is ready with Bread on the Counter and Butter in hand",
			board.is_visible_in_tree() and toast.size() == 1 and toast[0].ready and toast[0].done == 1)
	await _move(board.tickets()[board.entries.find(toast[0])].get_global_rect().get_center())
	await _wait(0.3)
	_check("Menu Board: pointing at a ticket numbers its cards", ui._views.any(func(v: CardView) -> bool:
			return v.card.def.id == "butter" and v.get_node("%Hint").visible and v.get_node("%Hint").text == "2"))
	_shot("5f_menu_board")
	duel.hand = real_hand
	duel.stations[0] = _inst(duel, ["bread", "beef", "tomato", "bread", "butter", "egg", "onion"])
	duel.rival_intent = "knock"
	duel.changed.emit()
	await _wait(0.2)
	_check("combo: the rival's Knock intent shows", ui.get_node("%RivalIntentBubble").visible
			and "KNOCK" in ui.get_node("%RivalIntentText").text)
	duel.rival_intent = ""
	var badge := ui.get_node("%RivalCuisine").find_children("*", "Label", true, false) \
			.map(func(l: Label) -> String: return l.text)
	_check("rival badge: HOME + WEAK emblems before discovery (%s)" % str(badge), badge == ["HOME", "WEAK"])
	# 3 dishes = +3 Flow: keep this Serve from opening a pick (the Flow test below opens one).
	duel.kitchen("player").flow = -10
	if duel.can_serve(0).ok:
		# Head room: a lucky Weak or Flow roll must not knock the rival out before the rival-turn checks.
		duel.enemy.max_confidence += 1000
		duel.enemy.confidence += 1000
		var rival_before := duel.enemy.confidence
		await _click(_serve_button(ui, 0).get_global_rect().get_center())
		# Layout D count-up: cards light one by one, then the slot slams and the damage flies.
		await _wait(1.2)
		_check("the Serve count-up runs before the damage lands", ui._counting and not duel.served_this_turn)
		_check("each card of the tally rings a higher note", ui._cu_step >= 2)
		_shot("5d_countup")
		_crop("5e_countup", Rect2(0.1, 0.35, 0.8, 0.45))
		# The attack: the bar drops bolt by bolt while the duel itself still waits for the last one.
		var bar: HpBar = ui.hp_bar("enemy")
		var steps := {}
		var t0 := Time.get_ticks_msec()
		while not duel.served_this_turn and Time.get_ticks_msec() - t0 < 9000:
			steps[bar.ratio] = true
			if steps.size() == 4 and not steps.has("shot"):
				steps["shot"] = true
				_shot("5g_attack")
			await process_frame
		_check("the Confidence bar drops card by card (%d values)" % steps.size(), steps.size() >= 6)
		await _wait(0.35)
		_check("the bar ends on the real Confidence", is_equal_approx(bar.ratio, float(duel.enemy.confidence) / duel.enemy.max_confidence))
		_shot("6_served")
		_crop("6a_served", Rect2(0.0, 0.1, 0.75, 0.45))
		_check("the bell serves the whole Counter (%d damage, heat %d, locked %s)" % [rival_before - duel.enemy.confidence,
				duel.player.heat, ui._locked()],
				duel.served_this_turn and duel.stack(0).is_empty() and rival_before - duel.enemy.confidence >= 300)
	duel.kitchen("player").flow = 0
	await _wait(0.6)
	# The Serve count-up and dish reveal keep the HUD locked a while; End Turn only works after.
	await _until(func() -> bool: return not ui._locked(), 6.0)
	# Turn sequence (GRAND_DESIGN §1): RIVAL'S TURN banner → paced steps → YOUR TURN banner.
	var et: Control = ui.get_node("%EndTurn")
	await _move(et.get_global_rect().get_center())
	var hov := root.gui_get_hovered_control()
	print("  diag before End Turn: phase=%s turn=%d locked=%s busy=%s announcer=%s disabled=%s hovered=%s rival=%d" % [
			duel.phase, duel.turn, ui._locked(), ui._busy, ui._announcer.visible, et.disabled,
			hov.get_path() if hov else "null", duel.enemy.confidence])
	await _click(et.get_global_rect().get_center())
	await _wait(0.4)
	_check("end turn hands over to the rival", duel.phase == "enemy" and duel.turn == 1)
	_check("input is locked on the rival turn", ui._locked() and ui.get_node("%EndTurn").disabled)
	_shot("7_rival_banner")
	await _wait(1.3)
	_shot("7b_rival_acting")
	var t0 := Time.get_ticks_msec()
	var banner_shot := false
	while duel.phase == "enemy" and Time.get_ticks_msec() - t0 < 12000:
		if not banner_shot and ui._announcer.showing == "YOUR TURN":
			await _wait(0.3)
			_shot("7c_your_turn_banner")
			banner_shot = true
		await _wait(0.05)
	var normal_ms := Time.get_ticks_msec() - t0 + 1700
	if not banner_shot:
		await _until(func() -> bool: return ui._announcer.showing == "YOUR TURN", 1.5)
		await _wait(0.3)
		_shot("7c_your_turn_banner")
	_check("rival turn is paced (2-8 s): %d ms" % normal_ms, normal_ms > 2000 and normal_ms < 8000)
	await _wait(1.6)
	_check("end turn button advances the turn", duel.turn == 2)
	_check("input unlocks on the player's turn", not ui._locked())
	# Drafting rival (GRAND_DESIGN §3.5): face-down stations, never a card face.
	var rk: Control = ui.get_node("%RivalKitchen")
	# Layout D keeps the rival tray (short dishes) on screen, Focus Mode too.
	_check("rival kitchen shows for a drafting rival", rk.visible == duel.drafting())
	_check("rival cards are never drawn face up", rk.find_children("*", "CardView", true, false).is_empty())
	_crop("7d_rival_kitchen", Rect2(0.55, 0.15, 0.4, 0.45))
	# Fast-forward: hold Space through a whole rival turn.
	await _click(ui.get_node("%EndTurn").get_global_rect().get_center())
	_space(true)
	var t1 := Time.get_ticks_msec()
	await _wait(0.3)
	_check("holding Space speeds the rival up", Engine.time_scale > 1.0)
	while duel.phase == "enemy" and Time.get_ticks_msec() - t1 < 12000:
		await _wait(0.05)
	_space(false)
	var fast_ms := Time.get_ticks_msec() - t1
	_check("fast-forward is quicker: %d vs %d ms" % [fast_ms, normal_ms], fast_ms < normal_ms * 0.7)
	await _wait(1.6)
	_check("time scale back to normal", Engine.time_scale == 1.0)
	_shot("7_turn2")
	_crop("7a_player_hud", Rect2(0, 0.72, 0.4, 0.28))
	_crop("7b_rival", Rect2(0.75, 0.08, 0.25, 0.32))
	# Chef's Flow (GRAND_DESIGN §5): one Perfect Serve short, then a Perfect Toast opens the pick.
	var pk := duel.kitchen("player")
	pk.flow = pk.flow_threshold() - 1
	duel.stations[0] = _inst(duel, ["bread", "butter"])
	duel.changed.emit()
	await _wait(0.3)
	await _click(_serve_button(ui, 0).get_global_rect().get_center())
	await _wait_served(duel)
	await _wait(1.0)
	_check("the pick waits for the dish reveal", not ui.get_node("%FlowPick").visible)
	var pick: Control = ui.get_node("%FlowPick")
	await _until(func() -> bool: return pick.visible, 6.0)
	var cards := ui.get_node("%FlowChoices").get_children()
	_check("Chef's Flow opens a pick of 3", pick.visible and cards.size() == 3)
	_check("input is locked while picking", ui._locked() and not duel.end_turn().ok)
	await _wait(0.5)
	_shot("7e_flow_pick")
	# The backdrop keeps moving while the pick is open (rays turn, confetti falls, cards bob).
	var fx: LuxeFx = pick.get_node("Fx")
	var moved: bool = await _moves("7e2_flow_pick_later", 1.2)
	_check("the pick's light and confetti keep moving", moved and fx.is_processing() and fx._bits.size() > 0)
	if pk.offer.size() < 2 or cards.size() < 2:
		print("ABORT: no Chef's Flow pick to click (offer %d, cards %d)" % [pk.offer.size(), cards.size()])
		failures += 1
		quit(1)
		return
	var chosen: String = pk.offer[1].id
	await _click((cards[1] as Control).get_global_rect().get_center())
	await _wait(0.3)
	_check("clicking a card takes that modifier", pk.mod(chosen) == 1 and not pick.visible and not ui._locked())
	_check("the pick FX stops and frees its confetti when it closes", not fx.is_processing() and fx._bits.is_empty())
	_check("the HUD shows the modifier", ui.get_node("%PlayerFlow").get_child_count() >= 2)
	await _wait(1.2)
	_crop("7f_player_flow", Rect2(0, 0.62, 0.4, 0.38))
	# Almanac mid-duel (GRAND_DESIGN §6.4): the HUD book button pauses the duel.
	var alm: Control = ui.get_node("%Almanac")
	await _click(ui.get_node("%AlmanacButton").get_global_rect().get_center())
	await _wait(0.3)
	_check("HUD book button opens the Almanac and pauses", alm.visible and paused)
	_check("input is locked while it is open", ui._locked())
	await _click(ui.get_node("%AlmanacTabs/Recipes").get_global_rect().get_center())
	await _wait(0.2)
	await _click(ui.get_node("%FinderChips/SPICE").get_global_rect().get_center())
	await _wait(0.2)
	var known: Array[RecipeDef] = []
	for r: RecipeDef in GameDB.all("recipes"):
		if keeper.almanac.knows_recipe(r.id):
			known.append(r)
	var rows := ui.get_node("%AlmanacList").get_children().filter(func(n: Node) -> bool: return n.has_meta("key"))
	var want := Almanac.find(known, ["SPICE"]).size()
	_check("finder chip filters the recipes: %d rows, want %d" % [rows.size(), want], want > 0 and rows.size() == want)
	_shot("7g_almanac_finder")
	await _click(ui.get_node("%AlmanacTabs/Rivals").get_global_rect().get_center())
	await _wait(0.2)
	var tile: Control = ui.get_node("%AlmanacList").find_child("tony", true, false)
	if tile:
		await _click(tile.get_global_rect().get_center())
		await _wait(0.2)
	var texts := ui.get_node("%DetailBox").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check("rival tile shows Tony in the detail", texts.has("Tony"))
	_shot("7h_almanac_rival")
	await _click(ui.get_node("%AlmanacClose").get_global_rect().get_center())
	await _wait(0.2)
	_check("Close unpauses and unlocks", not alm.visible and not paused and not ui._locked())
	# On the rival's turn Tab only queues it: it opens when the player's turn starts.
	await _click(ui.get_node("%EndTurn").get_global_rect().get_center())
	await _wait(0.4)
	_key(KEY_TAB)
	await _wait(0.2)
	_check("Tab on the rival turn waits", duel.phase == "enemy" and not alm.visible and ui._almanac_queued)
	var t2 := Time.get_ticks_msec()
	while not alm.visible and Time.get_ticks_msec() - t2 < 14000:
		await _wait(0.1)
	if not (alm.visible and paused):
		print("  diag: visible=%s paused=%s " % [alm.visible, paused] + "phase=%s busy=%s running=%s announcer=%s drag=%s sdrag=%s over=%s queued=%s flow=%s" % [duel.phase, ui._busy, ui.director.running, ui._announcer.visible, ui._drag, ui._sdrag, duel.over(), ui._almanac_queued, ui.get_node("%FlowPick").visible])
	_check("queued Almanac opens on the player's turn", alm.visible and paused and duel.phase == "player")
	_key(KEY_ESCAPE)
	await _wait(0.2)
	_check("Esc closes it", not alm.visible and not paused)
	# Signature Dish cutscene (FX_MASTERPLAN.md §6.2): cut-in, close-up, back to the duel.
	# The close-up freezes game time, so these waits are on real time.
	duel.signature_served.emit("player", "Omelette")
	await _real_wait(0.15)
	_shot("8_cutin")
	_check("Signature starts the cutscene", main.signature_cutscene.playing)
	await _real_wait(0.55)
	_shot("8a_closeup")
	if main.focus_mode:
		_check("Focus Mode: no close-up (no chefs)", not main.stage.cut_camera.current)
	else:
		_check("close-up camera during the cutscene", main.stage.cut_camera.current)
	var t3 := Time.get_ticks_msec()
	while main.signature_cutscene.playing and Time.get_ticks_msec() - t3 < 6000:
		await _real_wait(0.1)
	_check("cutscene ends, duel camera and input back", not main.signature_cutscene.playing
			and main.stage.camera.current and not ui._locked())
	# Emote
	ui._emote.pop("smug")
	await _wait(0.4)
	_crop("8b_emote", Rect2(0.45, 0.0, 0.4, 0.4))
	# Win: emote Sad, FINISHED, YOU WINS!, then the overlay
	duel._lose_confidence("enemy", 9999, "pressure")
	duel.changed.emit()
	await _wait(1.0)
	_shot("9a_finished")
	await _wait(1.2)
	_shot("9b_you_wins")
	await _wait(2.2)
	_check("victory overlay shows after the announcer", ui.get_node("%Overlay").visible)
	_shot("9_victory")
	_check("victory confetti keeps falling", await _moves("9c_victory_later", 1.0))
	_end()


func _end() -> void:
	print("UI DRIVE: %s" % ("all checks passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


func _check(label: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", label])


func _inst(duel: Duel, ids: Array) -> Array[CardInstance]:
	var out: Array[CardInstance] = []
	for i in ids.size():
		out.append(CardInstance.new(90000 + i, GameDB.card(ids[i])))
	return out


## Waits for a Serve to land (the layout D count-up plays first).
## Waits until `cond` is true or `timeout` seconds pass (state-based, so slow machines do not fail).
func _until(cond: Callable, timeout: float) -> void:
	var t := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t < timeout * 1000.0:
		await _wait(0.05)


func _wait_served(duel: Duel) -> void:
	var t := Time.get_ticks_msec()
	while not duel.served_this_turn and Time.get_ticks_msec() - t < 8000:
		await _wait(0.05)


func _serve_button(ui: Node, station: int) -> BaseButton:
	return ui.serve_button(station)


func _card_point(v: CardView) -> Vector2:
	var r := v.visual_rect()
	return r.position + Vector2(r.size.x / 2.0, r.size.y * 0.3)


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _real_wait(t: float) -> void:
	await create_timer(t, true, false, true).timeout


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await process_frame


func _button(p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await process_frame


func _click(p: Vector2) -> void:
	await _move(p)
	await _wait(0.05)
	await _button(p, true)
	await _button(p, false)


func _drag(from: Vector2, to: Vector2, shot := "") -> void:
	await _move(from)
	await _wait(0.25)
	await _button(from, true)
	for i in range(1, 13):
		await _move(from.lerp(to, i / 12.0))
	await _wait(0.05)
	if shot != "":
		_shot(shot)
	await _button(to, false)



## Two frames `t` seconds apart differ (the FX keeps moving); saves the second as <shot>.png.
func _moves(shot: String, t: float) -> bool:
	var a := root.get_texture().get_image()
	await _wait(t)
	var b := root.get_texture().get_image()
	b.save_png(out_dir.path_join(shot + ".png"))
	var diff := 0
	for y in range(0, a.get_height(), 4):
		for x in range(0, a.get_width(), 4):
			if not a.get_pixel(x, y).is_equal_approx(b.get_pixel(x, y)):
				diff += 1
	print("  %s: %d sampled pixels changed in %.1f s" % [shot, diff, t])
	return diff > 200


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


## Save a region (fractions of the window) at full resolution, for close inspection.
func _crop(name: String, f: Rect2) -> void:
	var img := root.get_texture().get_image()
	var sz := Vector2(img.get_size())
	var r := Rect2i(Vector2i(f.position * sz), Vector2i(f.size * sz))
	img.get_region(r).save_png(out_dir.path_join(name + ".png"))


func _space(down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = down
	Input.parse_input_event(e)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e)
