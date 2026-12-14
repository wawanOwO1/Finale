extends SceneTree
## The Gauntlet debug tool (debug/gauntlet_debug.tscn) in a window: jump from the title to Ante 2's
## Big table, the odds buttons, the VS pose, Win this duel, then a jump to Ante 3's Head Chef.
## Saves screenshots. Run (needs a window):
##   godot --path godot --resolution 1600x900 --script res://tests/debug_drive.gd -- <out_dir>

var out_dir := ""
var failures := 0
var dbg: Node
var main: Node
var town: TownView


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	dbg = load("res://debug/gauntlet_debug.tscn").instantiate()
	(dbg.get_node("Main/SeasonDirector") as SeasonDirector).persist = false
	(dbg.get_node("Main/GauntletDirector") as GauntletDirector).run_seed = 21
	dbg.odds_runs = 10
	root.add_child(dbg)
	main = dbg.get_node("Main")
	town = dbg.get_node("Main/Town")
	await _wait(1.0)

	_check("the game opens on the title, the debug panel closed", town.is_open("Title") and not dbg.get_node("%Panel").visible
			and dbg.get_node("%Toggle").visible)
	dbg._toggle()
	dbg.get_node("%Ante").select(1)
	dbg.get_node("%Table").select(1)
	dbg._jump()
	await _wait(1.5)
	var g := main.season as Gauntlet
	_check("Jump starts a Gauntlet and lands on Ante 2, Big table", g != null and g.ante == 2 and g.table == 1 and town.is_open("Ante"))
	_check("earlier tables counted as won, with a level-up", g.wins == 4 and g.level == 2 and g.pending_level_ups == 0)
	_shot("d1_ante2_big")
	await dbg._odds(false)
	_check("odds for this table are logged", "This table" in dbg.get_node("%Log").text)
	_check("odds do not touch the real run", g.ante == 2 and g.table == 1 and g.wins == 4)
	await dbg._odds(true)
	_check("odds for the rest of the run are logged", "Rest of the run" in dbg.get_node("%Log").text)
	_shot("d2_odds")

	dbg._toggle()
	town.press("fight")
	await _wait(0.6)
	_check("the VS screen", town.is_open("Vs"))
	_shot("d3_vs")
	town.press(true)
	var t0 := Time.get_ticks_msec()
	while not main.ui.get_node("%StartButton").is_visible_in_tree() and Time.get_ticks_msec() - t0 < 5000:
		await _wait(0.1)
	await _wait(0.3)
	await _click(main.ui.get_node("%StartButton").get_global_rect().get_center())
	t0 = Time.get_ticks_msec()
	while (main.duel == null or main.ui._busy or main.duel.phase != "player") and Time.get_ticks_msec() - t0 < 15000:
		await _wait(0.1)
	_check("Win this duel is live in the duel", not dbg.get_node("%Win").disabled)
	dbg._end_duel(true)
	t0 = Time.get_ticks_msec()
	while not main.ui.get_node("%EndBox").is_visible_in_tree() and Time.get_ticks_msec() - t0 < 12000:
		await _wait(0.1)
	_check("the duel is won", main.duel.phase == "won")
	await _click(main.ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.6)
	town.press("ok")
	await _wait(0.4)
	if town.is_open("Picker"):
		town.press(-1)
		await _wait(0.4)
	_check("after the win: the street", town.is_open("Street") and g.table == 2)
	dbg.get_node("%Ante").select(2)
	dbg.get_node("%Table").select(2)
	dbg._jump()
	await _wait(1.2)
	_check("a jump from the street lands on Ante 3's Head Chef", g.ante == 3 and g.table == 2 and town.is_open("Ante"))
	_shot("d4_ante3_boss")
	print("DEBUG DRIVE: %s" % ("all checks passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


func _check(label: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", label])


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _click(p: Vector2) -> void:
	for down in [true, false]:
		var m := InputEventMouseMotion.new()
		m.position = p
		m.global_position = p
		root.push_input(m, true)
		await process_frame
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		root.push_input(e, true)
		await process_frame


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
