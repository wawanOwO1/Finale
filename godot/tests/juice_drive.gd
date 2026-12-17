extends SceneTree
## Motion in the town and on the Menu Board (GDD §7): a bought card flies to the Deck counter, Tips count
## down, a refused buy shakes, bought tools get a SOLD stamp, beaten tables get their stamp and the arrow
## hops on; a ready ticket swings, a served one is stamped, the picked Flow card flies off. Checks that each
## one plays and cleans up after itself, and saves frames.
## Run (needs a window, not --headless):
##   godot --path godot --resolution 1600x900 --script res://tests/juice_drive.gd -- <out_dir>

var out_dir := ""
var failures := 0
var main: Node
var town: TownView


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var save_path := out_dir.path_join("juice_drive_run.save")
	DirAccess.remove_absolute(save_path)
	main = load("res://scenes/main.tscn").instantiate()
	var sd: SeasonDirector = main.get_node("SeasonDirector")
	sd.save_path = save_path
	sd.run_seed = 5
	(main.get_node("AlmanacKeeper") as AlmanacKeeper).save_path = out_dir.path_join("juice_drive_almanac.save")
	(main.get_node("GauntletDirector") as GauntletDirector).records_path = out_dir.path_join("juice_drive_rec.save")
	(main.get_node("GauntletDirector") as GauntletDirector).run_seed = 9
	root.add_child(main)
	town = main.get_node("Town")
	if town.coach:
		town.coach.enabled = false
	await _wait(0.8)
	town.press("gauntlet")
	await _wait(0.4)
	town.press("grill")
	await _wait(0.6)
	var g := main.season as Gauntlet
	var layer: Control = town.get_node("%FlyLayer")

	# The Market.
	g.run.tips = 2000
	town.press("back")
	await _wait(0.4)
	town.press("market")
	await _wait(0.8)
	var deck := g.run.deck.size()
	town.press("card:0")
	await _wait(0.12)
	_shot("j1_fly_a")
	var mid := int(_tips())
	_check("Tips count down instead of jumping", mid < 2000 and mid > g.run.tips, str(mid))
	await _wait(0.25)
	_shot("j1_fly_b")
	_check("the bought card is on its way to the Deck", g.run.deck.size() == deck + 1 and layer.get_child_count() == 1)
	await _wait(0.6)
	_check("it landed and cleaned up, the Tips are right", layer.get_child_count() == 0 and int(_tips()) == g.run.tips)
	var tool := "tool:" + g.tools_for_sale()[0].id
	town.press(tool)
	await _wait(0.35)
	_shot("j2_sold")
	_check("a bought tool leaves with a SOLD stamp", layer.get_child_count() == 1, "%d flying, %s, tips %d" % [layer.get_child_count(), tool, g.run.tips])
	await _wait(0.7)
	_check("and is gone", layer.get_child_count() == 0)
	g.run.tips = 0
	town.press("card:1")
	await _wait(0.1)
	var b: Button = town._button_for("card:1")
	var x := b.position.x
	await _wait(0.5)
	_check("a card you cannot pay for shakes and settles", not is_equal_approx(b.position.x, x), "%s" % x)
	_check("no card flew", layer.get_child_count() == 0)

	# The Almanac over the hub, and the wipe between two screens.
	town.press("back")
	await _wait(0.6)
	town.press("almanac")
	await _wait(0.4)
	var alm: AlmanacView = main.ui.get_node("%Almanac")
	_shot("j2_almanac")
	_check("the hub opens the Almanac", alm.visible and paused)
	alm.close()
	await _wait(0.3)
	_check("and it closes back on the hub", not alm.visible and not paused and town.is_open("Hub"))
	_shot("j2_hub")
	town.press("books")
	await _wait(0.1)
	_shot("j2_wipe_a")
	_check("the old screen stays until it is covered", main.wipe.closing() and town.get_node("%Hub").visible and not town.get_node("%Bookshop").visible)
	await _wait(0.25)
	_shot("j2_wipe_b")
	_check("the new one opens under the cloth", town.get_node("%Bookshop").visible and not town.get_node("%Hub").visible)
	await _wait(0.5)
	_check("the cloth is gone", not main.wipe.busy() and not main.wipe.visible)

	# The Ante: beat the Small table, then look again.
	town.press("back")
	await _wait(0.4)
	town.press("arena")
	await _wait(0.6)
	var row: Control = town.get_node("%AnteRow")
	var mark: Control = town.get_node("%StepMarker")
	_check("the arrow stands over table 1", mark.visible and _over(mark, row.get_child(0)))
	g.table_states = PackedStringArray(["won", "current", "locked"])
	g.table = 1
	town.press("back")  # the hub and in again
	await _wait(0.4)
	town.press("arena")
	await _wait(0.46)
	_shot("j3_stamp")
	await _wait(0.5)
	_shot("j3_hop")
	await _wait(0.8)
	_shot("j3_done")
	var st: Stamp = row.get_child(0).find_child("Stamp", true, false)
	_check("the beaten table is stamped", st != null and st.modulate.a == 1.0 and st.scale.is_equal_approx(Vector2.ONE))
	_check("the arrow hopped to table 2", _over(mark, row.get_child(1)))
	town.press("back")
	await _wait(0.3)
	_check("the arrow leaves with the screen", not mark.visible)

	# The bracket, with the tables standing in for its rounds.
	var rounds: Array[Dictionary] = g.ante_tables()
	town._steps_seen["bracket %d" % g.run_seed] = 0
	town.bracket(rounds, 2)
	await _wait(1.6)
	_shot("j4_bracket")
	_check("the bracket does the same", _over(mark, town.get_node("%BracketRow").get_child(1)))

	# The duel.
	town.press("arena")
	await _wait(0.3)
	town.press("fight")
	await _wait(1.0)
	var ui: DuelUI = main.ui
	var duel: Duel = main.duel
	await _until(func() -> bool: return duel.phase == "player" and not ui._locked(), 20.0)
	var board: MenuBoard = ui.get_node("%MenuBoard")
	var r := GameDB.recipe("toast")
	board._was_ready.clear()
	board._swings.clear()
	board.refresh(duel.kitchen("player").recipes, _cards(r), duel.hand, 3)
	await _wait(0.2)
	_check("a ticket that becomes ready swings", not board._swings.is_empty(), str(board._swings))
	_shot("j5_swing")
	board.stamp([r])
	board.refresh(duel.kitchen("player").recipes, [], duel.hand, 3)
	await _wait(0.4)
	_shot("j5_served")
	_check("a served ticket is stamped and stays on the rail", board._stamps.has(r.id)
			and board.entries.any(func(e: Dictionary) -> bool: return e.recipe.id == r.id))
	await _wait(1.6)
	_check("the board rests again", not board.is_processing())
	var choices: Array[ModifierDef] = []
	choices.assign(GameDB.all("modifiers").slice(0, 3))
	var pk := duel.kitchen("player")
	pk.offer = choices
	ui.show_flow_pick(choices)
	await _wait(0.6)
	ui._pick_flow(choices[0].id)
	await _wait(0.3)
	_shot("j6_pick")
	var flying := ui.get_node("%Floaters").get_children().filter(func(n: Node) -> bool: return n is FlowPickCard)
	_check("the picked card flies, the others drop", flying.size() == 3 and not ui.get_node("%FlowPick").visible)
	await _wait(0.6)
	flying = ui.get_node("%Floaters").get_children().filter(func(n: Node) -> bool: return n is FlowPickCard)
	_check("and they are gone", flying.is_empty())
	duel.hype = 60
	duel.changed.emit()
	await _wait(0.1)
	var v: float = ui.get_node("%HypeBar").value
	await _wait(0.5)
	_check("Hype fills smoothly", v > 0.0 and v < 60.0 and is_equal_approx(ui.get_node("%HypeBar").value, 60.0), str(v))

	# The menu over the duel: volume, then out to the title.
	var menu: PauseMenu = main.pause_menu
	_key(KEY_ESCAPE)
	await _wait(0.3)
	_shot("j7_menu")
	_check("Esc opens the menu, leaving has a price", menu.is_open() and menu.get_node("%Quit").visible and menu.get_node("%QuitNote").text != "")
	var bus := AudioServer.get_bus_index(&"Music")
	var db := AudioServer.get_bus_volume_db(bus)
	menu.get_node("%MusicDown").pressed.emit()
	_check("Music - turns the bus down", AudioServer.get_bus_volume_db(bus) < db and menu.get_node("%MusicValue").text == "90%")
	for i in 9:
		menu.get_node("%MusicDown").pressed.emit()
	_check("0% is silent", AudioServer.is_bus_mute(bus))
	for i in 10:
		menu.get_node("%MusicUp").pressed.emit()
	_check("100% is the level it had", is_equal_approx(AudioServer.get_bus_volume_db(bus), db) and not AudioServer.is_bus_mute(bus))
	var turn := duel.turn
	_key(KEY_E)
	await _wait(0.1)
	_check("the duel does not hear E under the menu", duel.turn == turn and duel.phase == "player")
	_key(KEY_ESCAPE)
	await _wait(0.3)
	_check("Esc closes it", not menu.is_open())
	menu.open()
	menu.get_node("%Quit").pressed.emit()
	_check("Main menu asks first", menu.is_open())
	current_scene = main
	menu.get_node("%Quit").pressed.emit()
	await _wait(1.5)
	main = current_scene
	_check("then the title, as after a fresh start", main != null and main.town.is_open("Title") and main.town.visible and main.duel == null)
	_shot("j7_title")

	print("JUICE DRIVE: %s" % ("all checks passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


func _cards(r: RecipeDef) -> Array[CardInstance]:
	var out: Array[CardInstance] = []
	for req in r.requires:
		for c: CardDef in GameDB.all("cards"):
			if req == "card:" + c.id or c.tags.has(req):
				out.append(CardInstance.new(9000 + out.size(), c))
				break
	return out


func _tips() -> String:
	return (town.get_node("%Hud").get_child(0).find_children("*", "Label", true, false)[0] as Label).text


func _over(mark: Control, to: Control) -> bool:
	return absf(mark.get_global_rect().get_center().x - to.get_global_rect().get_center().x) < 8.0


func _check(what: String, ok: bool, more := "") -> void:
	if not ok:
		failures += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", what, "" if ok or more == "" else "  (%s)" % more])


func _shot(shot: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(shot + ".png"))


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e)


func _until(f: Callable, limit: float) -> void:
	var t := 0.0
	while not f.call() and t < limit:
		await _wait(0.1)
		t += 0.1


func _wait(t: float) -> void:
	await create_timer(t).timeout
