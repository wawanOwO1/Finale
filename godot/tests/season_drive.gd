extends SceneTree
## Calendar run drive (GDD §5) in the real game: Day 1 vs Tony, the hub, the Market, an Arena
## loss that keeps the run going, Continue from the save, then Championship day. Saves screenshots.
## Run (needs a window, not --headless):
##   godot --path godot --resolution 1600x900 --script res://tests/season_drive.gd -- <out_dir>

var out_dir := ""
var failures := 0
var main: Node
var ui: DuelUI
var view: CoursePathView
var save_path := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	save_path = out_dir.path_join("season_drive_run.save")
	DirAccess.remove_absolute(save_path)
	await _boot()

	_check("a new run opens on Day 1", view.is_open() and _kicker() == "DAY 1" and _cards() == 1)
	_shot("s1_day1")
	view.pick(0)
	await _wait(0.4)
	await _start_duel()
	_check("Day 1 is Tony, ROUND 1", main.duel.enemy_def.id == "tony" and ui.round_number == 1)
	await _finish(true)
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	_check("results show the starter purse", view.is_open() and _title() == "Victory" and "+100 Tips" in _text())
	_shot("s2_results")
	view.pick(0)
	await _wait(0.4)
	await _skip_level_ups()
	_check("then the hub on Day 2", _kicker().begins_with("DAY 2") and _cards() == 5 and main.run.tips == 100)
	_check("the strip shows 8 days", ui.get_node("%CourseStrip").get_children().filter(func(n: Node) -> bool: return n is PanelContainer).size() == 8)
	_shot("s3_hub")

	view.pick(1)
	await _wait(0.4)
	_check("Market menu", _kicker() == "MARKET" and _cards() == 2)
	view.pick(0)
	await _wait(0.4)
	_check("Market shows 5 cards with prices", _cards() == 5 and "Tips" in _text())
	_shot("s4_market")
	var deck_before: int = main.run.deck.size()
	view.pick(0)
	await _wait(0.4)
	_check("buying adds the card and spends Tips", main.run.deck.size() == deck_before + 1 and main.run.tips < 100)
	view.pick(-1)
	await _wait(0.3)
	view.pick(-1)
	await _wait(0.3)
	_check("back at the hub", _kicker().begins_with("DAY 2"))

	view.pick(0)
	await _wait(0.4)
	_check("the Arena offers 3 duels", _kicker() == "THE GRAND PLATE" and _cards() == 3 and "EASY" in _text() and "HARD" in _text())
	_shot("s5_arena")
	var offer: Dictionary = main.season.arena_offers()[2]
	view.pick(2)
	await _wait(0.4)
	await _start_duel()
	_check("the Hard rival is scaled up", main.duel.enemy_def.id == offer.enemy
			and main.duel.enemy.max_confidence > GameDB.enemy(offer.enemy).confidence)
	var tips: int = main.run.tips
	await _finish(false)
	_check("a free-day loss says Continue", ui.get_node("%RestartButton").text == "Continue")
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	_check("results show the lost Tips", _title() == "Defeat" and "lost duel" in _text())
	_shot("s6_defeat")
	view.pick(0)
	await _wait(0.4)
	await _skip_level_ups()
	_check("the run goes on: hub on Day 3, Tips down 30%", _kicker().begins_with("DAY 3")
			and main.run.tips == tips - floori(tips * 0.3))
	tips = main.run.tips

	main.queue_free()
	await _wait(0.3)
	await _boot()
	_check("reloading offers Continue", view.is_open() and _kicker() == "FINALE" and _cards() == 2)
	_shot("s7_continue")
	view.pick(0)
	await _wait(0.4)
	_check("Continue returns to Day 3 with the same Tips", _kicker().begins_with("DAY 3") and main.run.tips == tips)

	main.season.day = 7
	view.pick(0)
	await _wait(0.4)
	view.pick(0)
	await _wait(0.4)
	await _start_duel()
	await _finish(true)
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	view.pick(0)
	await _wait(0.4)
	await _skip_level_ups()
	_check("after Day 7 comes Championship day, round 1", _kicker() == "CHAMPIONSHIP DAY" and _title() == "Round 1 of 5")
	_shot("s8_championship")
	DirAccess.remove_absolute(save_path)
	print("SEASON DRIVE: %s" % ("all checks passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


func _boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	var sd: SeasonDirector = main.get_node("SeasonDirector")
	sd.save_path = save_path
	sd.run_seed = 5
	var keeper: AlmanacKeeper = main.get_node("AlmanacKeeper")
	keeper.save_path = out_dir.path_join("almanac_season.save")
	root.add_child(main)
	ui = main.get_node("DuelUI")
	view = ui.course_path()
	await _wait(0.8)


## Level-up picks and card rewards that may sit between screens: take the first / skip.
func _skip_level_ups() -> void:
	for _i in 6:
		if _kicker() == "LEVEL UP":
			view.pick(0)
		elif _kicker() == "REWARD":
			view.pick(-1)
		else:
			return
		await _wait(0.4)


func _kicker() -> String:
	return ui.get_node("%CourseKicker").text


func _title() -> String:
	return ui.get_node("%CourseTitle").text


## All label text on the open cards.
func _text() -> String:
	var out := ""
	for l in ui.get_node("%CourseCards").find_children("*", "Label", true, false):
		out += (l as Label).text + "
"
	return out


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
	while not ui.get_node("%Overlay").visible and Time.get_ticks_msec() - t0 < 12000:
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
