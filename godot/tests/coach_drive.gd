extends SceneTree
## Tips drive (Coach, GDD §7) in the real game: the recipe book tip, the Day 1 duel's step-by-step
## tips vs Tony (drag → score → serve → end turn), a town tip with its dim, and Skip tips.
## Saves screenshots.
## Run (needs a window, not --headless):
##   godot --path godot --resolution 1600x900 --script res://tests/coach_drive.gd -- <out_dir>

var out_dir := ""
var failures := 0
var main: Node
var ui: DuelUI
var town: TownView
var coach: Coach


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var save_path := out_dir.path_join("coach_drive_run.save")
	DirAccess.remove_absolute(save_path)
	main = load("res://scenes/main.tscn").instantiate()
	var sd: SeasonDirector = main.get_node("SeasonDirector")
	sd.save_path = save_path
	sd.run_seed = 5
	main.get_node("AlmanacKeeper").save_path = out_dir.path_join("almanac_coach.save")
	root.add_child(main)
	ui = main.get_node("DuelUI")
	town = main.get_node("Town")
	coach = main.get_node("Coach")
	await _wait(0.8)
	# Window tests switch the Coach off (in its _ready, after the first frame); this one is about it.
	coach.enabled = true
	coach.persist = false
	coach.reset()
	town._show_tips_state()

	_check("the title shows Tips: On", town.get_node("%TipsButton").visible and town.get_node("%TipsButton").text == "Tips: On")
	await _press("new")
	await _press("ok")
	await _press(true)
	await _wait(0.6)
	_check("the recipe book shows its tip with a ring", coach.current() == "cookbook" and coach.get_node("%CoachRing").visible)
	_shot("c1_cookbook_tip")
	await _click(coach.get_node("%CoachGotIt").get_global_rect().get_center())
	_check("Got it learns the tip", coach.current() == "" and coach.learned("cookbook"))
	await _start_duel()

	await _wait(0.3)
	_check("first player turn: the drag tip rings the Counter", coach.current() == "drag" and coach.get_node("%CoachRing").visible)
	_check("the tip box does not cover the Counter", not coach.get_node("%CoachBox").get_global_rect()
			.intersects(ui.get_node("%CounterSlab").get_global_rect()))
	var hinted: Array = ui._views.filter(func(v: CardView) -> bool: return v.get_node("%Hint").visible)
	_check("the opening hand numbers a recipe order (1, 2, …)", hinted.size() >= 2
			and hinted.any(func(v: CardView) -> bool: return v.get_node("%Hint").text == "1"))
	_shot("c2_drag_tip")
	_play_ingredient()
	await _wait(0.3)
	_check("placing a card learns the drag tip, the score tip follows", coach.learned("drag") and coach.current() == "score")
	_shot("c3_score_tip")
	await _click(coach.get_node("%CoachGotIt").get_global_rect().get_center())
	_play_ingredient()
	await _wait(0.3)
	_check("two cards on the Counter: the serve tip rings the bell", coach.current() == "serve")
	_shot("c4_serve_tip")
	main.duel.serve(0)
	main.duel.changed.emit()
	await _wait(0.4)
	_check("serving learns it, the end turn tip follows", coach.learned("serve") and coach.current() == "end_turn")
	_shot("c5_end_turn_tip")

	main.duel._lose_confidence("enemy", 999, "pressure")
	main.duel.changed.emit()
	var t0 := Time.get_ticks_msec()
	while not ui.get_node("%EndBox").is_visible_in_tree() and Time.get_ticks_msec() - t0 < 12000:
		await _wait(0.1)
	_check("the duel's end clears the duel tips", coach.current() == "")
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	await _press("ok")
	for _i in 6:
		if town.is_open("LevelUp") or town.is_open("Picker"):
			if coach.current() != "":
				await _click(coach.get_node("%CoachGotIt").get_global_rect().get_center())
			town.press(0 if town.is_open("LevelUp") else -1)
			await _wait(0.4)
	await _press("ok")
	await _wait(0.3)
	_check("the street opens with its tip over a dim", town.is_open("Street") and coach.current() == "street"
			and coach.get_node("%CoachDim").visible)
	_shot("c6_street_tip")
	await _click(coach.get_node("%CoachSkip").get_global_rect().get_center())
	_check("Skip tips turns them all off", not coach.is_on() and coach.current() == "")
	await _press("market")
	await _wait(0.3)
	_check("with tips off the Market opens without one", town.is_open("Market") and coach.current() == "")

	DirAccess.remove_absolute(save_path)
	print("COACH DRIVE: %s" % ("all checks passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


## Plays an ingredient that does not finish a dish, so the Serve below opens no Chef's Flow pick
## (the tutorial hand starts with Bread + Butter = Toast).
func _play_ingredient() -> void:
	var dishes: int = main.duel.combo_score().dishes.size()
	for c in main.duel.kitchen("player").hand:
		if c.def.is_ingredient() and c.def.cost <= main.duel.kitchen("player").fighter.heat \
				and main.duel.combo_score("player", c).dishes.size() == dishes:
			main.duel.play(c.uid, 0)
			main.duel.changed.emit()
			return


func _press(value: Variant) -> void:
	town.press(value)
	await _wait(0.4)


func _start_duel() -> void:
	await _click(ui.get_node("%StartButton").get_global_rect().get_center())
	var t0 := Time.get_ticks_msec()
	while (ui._busy or main.duel.phase != "player") and Time.get_ticks_msec() - t0 < 15000:
		await _wait(0.1)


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
	await _wait(0.1)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
