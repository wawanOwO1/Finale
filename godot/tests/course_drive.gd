extends SceneTree
## Course Path drive (LEVEL_DESIGN.md §2) in the real game: boots a run, picks Tony, wins,
## continues to the Rosa/Marco choice, wins again, passes a non-fight stop, loses to the
## leftover rival and checks that "New run" starts over. Saves screenshots.
## Run (needs a window, not --headless):
##   godot --path godot --resolution 1600x900 --script res://tests/course_drive.gd -- <out_dir>

var out_dir := ""
var failures := 0
var main: Node
var ui: DuelUI
var view: CoursePathView


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	main.calendar = false
	main.get_node("RunDirector").run_seed = 7
	var keeper: AlmanacKeeper = main.get_node("AlmanacKeeper")
	keeper.save_path = out_dir.path_join("almanac_course.save")
	DirAccess.remove_absolute(keeper.save_path)
	root.add_child(main)
	ui = main.get_node("DuelUI")
	view = ui.course_path()
	await _wait(0.8)

	_check("a run opens on the Course Path", view.visible and view.is_open())
	_check("step 1 has one card (Tony)", _cards() == 1 and main.run_director.options()[0].enemy == "tony")
	_check("the strip shows all 9 steps", ui.get_node("%CourseStrip").get_children().filter(func(n: Node) -> bool: return n is PanelContainer).size() == 9)
	_shot("c1_step1")
	await _click(_card_rect(0).get_center())
	await _wait(0.4)
	_check("picking Tony opens the Recipe Book", ui.get_node("%Cookbook").visible and not view.visible)
	await _start_duel()
	_check("the duel is against Tony, ROUND 1", main.duel.enemy_def.id == "tony" and ui.round_number == 1)
	await _finish(true)
	_check("the result button says Continue", ui.get_node("%RestartButton").text == "Continue")
	_shot("c2_won_tony")
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	_check("Continue opens the card reward", view.is_open() and not ui.get_node("%Overlay").visible
			and _cards() == 3 and ui.get_node("%CourseSkip").visible)
	var kitchen_label: Label = ui.get_node("%CourseCards").get_child(2).find_children("*", "Label", true, false)[0]
	_check("the last reward card is from Tony's kitchen", kitchen_label.text == "From Tony's kitchen")
	_shot("c2b_reward")
	var deck_before: int = main.run.deck.size()
	await _click(_card_rect(2).get_center())
	await _wait(0.5)
	_check("picking a reward adds it to the deck", main.run.deck.size() == deck_before + 1
			and GameDB.enemy("tony").kitchen_pool.has(main.run.deck.back()))
	_check("then the Course Path", view.is_open() and not ui.get_node("%CourseSkip").visible)
	_check("step 2 offers Rosa and Marco", _cards() == 2)
	_check("Tony's Tips are in the run", main.run.tips == GameDB.enemy("tony").tips and "Tips 20" in ui.get_node("%CourseInfo").text)
	_shot("c3_step2")
	view.pick(1)
	await _wait(0.4)
	await _start_duel()
	_check("the duel is against Marco, ROUND 2", main.duel.enemy_def.id == "marco" and ui.round_number == 2)
	# Second Wind (LEVEL_DESIGN.md §5): heal the run after the win, shown on the result.
	main.duel._take_modifier("player", GameDB.modifier("second_wind"))
	main.duel.player.confidence = 50
	await _finish(true)
	_check("the result names Second Wind", "Second Wind: +8 Confidence" in ui.get_node("%ResultLine3").text)
	_shot("c3b_second_wind")
	# Treat this win as an Elite (the drive never reaches Elodie): a Kitchen Tool pick follows the cards.
	main.run_director.current.kind = "elite"
	main.run_director.elite_book_chance = 0.0
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	_check("Second Wind restored the run (50 -> 58)", main.run.confidence == 58)
	var deck_now: int = main.run.deck.size()
	await _click(ui.get_node("%CourseSkip").get_global_rect().get_center())
	await _wait(0.5)
	_check("Skip leaves the deck as it was", main.run.deck.size() == deck_now)
	_check("an Elite then offers a Kitchen Tool (Family Recipe), with Skip", view.is_open() and _cards() == 1
			and ui.get_node("%CourseSkip").visible and ui.get_node("%CourseTitle").text == "Pick a Kitchen Tool")
	_shot("c3c_kitchen_tool")
	view.pick(0)
	await _wait(0.5)
	_check("the tool is kept in the run and shown", main.run.has_tool("family_recipe")
			and "Tools: Family Recipe" in ui.get_node("%CourseInfo").text)
	_check("step 3 offers 2 stops", _cards() == 2)
	_shot("c4_step3")
	var kinds: Array = main.run_director.options().map(func(o: Dictionary) -> String: return o.kind)
	var i := kinds.find("practice")
	if i >= 0:
		var before: int = main.run.confidence
		view.pick(i)
		await _wait(0.4)
		_check("Practice Kitchen shows Rest + 2 locked choices", view.is_open() and _cards() == 3)
		_shot("c5_practice")
		view.pick(0)
		await _wait(0.4)
		_check("Rest restores Confidence", main.run.confidence > before or before == main.run.max_confidence)
	else:
		view.pick(0)
		await _wait(0.4)
		_check("a stop that is not built yet says so", view.is_open() and _cards() == 1)
		_shot("c5_coming_soon")
		view.pick(0)
		await _wait(0.4)
	_check("step 4 is Rosa (the one you skipped)", view.is_open() and main.run_director.options() == [{kind = "duel", enemy = "rosa"}])
	view.pick(0)
	await _wait(0.4)
	await _start_duel()
	_check("the next duel holds the run's Kitchen Tool", main.duel.has_tool("family_recipe") and main.duel.recipe_heal_bonus() == 3)
	await _finish(false)
	_check("a loss says New run", ui.get_node("%RestartButton").text == "New run")
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	_check("New run starts over at Tony with no Tips", view.is_open() and main.run_director.options()[0].enemy == "tony"
			and main.run.tips == 0 and main.run.confidence == main.run.max_confidence and main.run.deck.size() == 10)
	print("COURSE DRIVE: %s" % ("all checks passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


func _cards() -> int:
	return ui.get_node("%CourseCards").get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()


func _card_rect(i: int) -> Rect2:
	var live := ui.get_node("%CourseCards").get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	return (live[i] as Control).get_global_rect()


## Recipe Book → Start, then wait for the VS screen and countdown to hand over input.
func _start_duel() -> void:
	await _click(ui.get_node("%StartButton").get_global_rect().get_center())
	var t0 := Time.get_ticks_msec()
	while (ui._busy or main.duel.phase != "player") and Time.get_ticks_msec() - t0 < 15000:
		await _wait(0.1)


func _finish(win: bool) -> void:
	main.duel._lose_confidence("enemy" if win else "player", 999, "pressure")
	main.duel.changed.emit()
	var t0 := Time.get_ticks_msec()
	while not ui.get_node("%EndBox").is_visible_in_tree() and Time.get_ticks_msec() - t0 < 12000:
		await _wait(0.1)
	_check("result overlay shows (%s)" % ("win" if win else "loss"), ui.get_node("%Overlay").visible)


func _check(label: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", label])


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await process_frame


func _button(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await process_frame


func _click(p: Vector2) -> void:
	await _move(p)
	await _wait(0.05)
	await _button(p, true)
	await _button(p, false)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
