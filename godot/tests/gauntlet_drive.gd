extends "res://tests/season_drive.gd"
## Gauntlet drive (GDD §5.11) in the real game: title → Ante screen → Tony → the street → skip the
## Big table → Rosa with her Boss Rule → card pick and level-up → Ante 2 → a loss ends the run → the
## record on the title. Saves screenshots.
## Run (needs a window, not --headless):
##   godot --path godot --resolution 1600x900 --script res://tests/gauntlet_drive.gd -- <out_dir>


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	save_path = out_dir.path_join("gauntlet_drive_run.save")
	DirAccess.remove_absolute(save_path)
	var rec_path := out_dir.path_join("gauntlet_drive_records.save")
	DirAccess.remove_absolute(rec_path)
	await _boot()
	var gd: GauntletDirector = main.get_node("GauntletDirector")
	gd.records_path = rec_path
	gd.run_seed = 9

	_check("the title offers the Gauntlet", town.is_open("Title") and town.get_node("%GauntletButton").visible)
	_shot("g0_title")
	await _press("gauntlet")
	_check("a run first picks its kitchen", town.is_open("Kitchens") and town.get_node("%KitchenRow").get_child_count() == 3)
	_shot("g0_kitchens")
	await _press("back")
	_check("the door goes back to the title", town.is_open("Title"))
	await _press("gauntlet")
	await _press("grill")
	var g := main.season as Gauntlet
	_check("the Gauntlet opens on the Ante screen", g != null and town.is_open("Ante") and town.get_node("%AnteRow").get_child_count() == 3)
	_check("the Grill's deck and books", g.run.kitchen == "grill" and g.run.deck == GameDB.deck("grill") and g.run.has_book("grill"))
	_check("Tony first, no Skip", g.current_table().enemy == "tony" and not town.get_node("%AnteSkip").visible)
	_shot("g1_ante1")
	await _press("fight")
	_check("Fight goes straight to the countdown: no book, no VS", not town.visible and not ui.get_node("%Cookbook").visible
			and not ui.get_node("%VsIntro").visible and ui.announcer().visible)
	await _start_duel()
	_check("the first duel numbers the cards", ui._views.any(func(v: CardView) -> bool: return v.get_node("%Hint").visible))
	_check("table 1 is ROUND 1, a loss would end the run", ui.round_number == 1 and ui.loss_ends_run)
	await _finish(true)
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	await _wait(1.2)  # Tips count up
	_check("results show the Small table Tips, no XP bar", town.is_open("Results") and "+%d Tips" % g.table_tips.small in _text("%ResultsLines")
			and not "XP" in _text("%ResultsLines"))
	await _press("ok")
	_check("then the street to shop", town.is_open("Street") and "Ante 1 / 3" in _text("%Hud"))
	_shot("g2_street")
	await _click(town.get_node("%HotBooks").get_global_rect().get_center())
	await _wait(0.4)
	_check("the Bookshop has no Rival Notes", town.is_open("Bookshop") and not town.get_node("%NotesList").visible)
	await _press("back")
	await _click(town.get_node("%HotArena").get_global_rect().get_center())
	await _wait(0.4)
	_check("the Arena goes back to the Ante screen, Big table lit", town.is_open("Ante") and g.table == 1
			and town.get_node("%AnteSkip").visible)
	_shot("g3_ante1_big")

	await _press("skip")
	await _skip_level_ups()
	_check("skipping moves to the Head Chef, no Skip there", town.is_open("Ante") and g.table == 2 and g.skipped == 1
			and not town.get_node("%AnteSkip").visible)
	await _press("fight")
	await _start_duel("g4_vs_rosa")
	_check("the Head Chef is Rosa with her Boss Rule", main.duel.enemy_def.id == "rosa" and Gauntlet.RULES.has(String(g.current.get("rule", ""))))
	await _finish(true)
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	await _press("ok")
	_check("a card pick after the Head Chef", town.is_open("Picker"))
	await _press(-1)
	_check("then the level-up", town.is_open("LevelUp"))
	await _press(0)
	_check("level 2, Ante 2, the street", g.level == 2 and g.ante == 2 and town.is_open("Street"))
	await _click(town.get_node("%HotArena").get_global_rect().get_center())
	await _wait(0.4)
	_check("Ante 2's screen", town.is_open("Ante") and g.ante_tables()[2].enemy == "elodie")
	_shot("g5_ante2")

	await _press("fight")
	_check("a Small table has no VS screen", not ui.get_node("%VsIntro").visible)
	await _start_duel()
	_check("later duels do not number the cards", ui._views.all(func(v: CardView) -> bool: return not v.get_node("%Hint").visible))
	await _finish(false)
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	await _press("ok")
	_check("a loss ends the run", town.is_open("EndScreen") and "Out at Ante 2" in town.get_node("%EndLines").text)
	_shot("g6_run_over")
	await _press("ok")
	_check("back on the title with the record", town.is_open("Title") and "Best: Ante 2" in town.get_node("%GauntletInfo").text)
	_check("the Season save was not touched", not FileAccess.file_exists(save_path))

	DirAccess.remove_absolute(rec_path)
	print("GAUNTLET DRIVE: %s" % ("all checks passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)
