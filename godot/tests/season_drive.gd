extends SceneTree
## Calendar run drive (GDD §5) in the real game, through the town screens (TownView): title, Day 1
## vs Tony, the street, the Market, the Arena lobby / board / VS, a loss that keeps the run going,
## Continue from the save, then Championship day's lobby and bracket. Saves screenshots.
## Run (needs a window, not --headless):
##   godot --path godot --resolution 1600x900 --script res://tests/season_drive.gd -- <out_dir>

var out_dir := ""
var failures := 0
var main: Node
var ui: DuelUI
var town: TownView
var save_path := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	# The run save lives in out_dir: a missing folder would make every save fail silently.
	DirAccess.make_dir_recursive_absolute(out_dir)
	save_path = out_dir.path_join("season_drive_run.save")
	DirAccess.remove_absolute(save_path)
	await _boot()

	_check("a new run opens on the title, no Continue", town.is_open("Title") and not town.get_node("%ContinueButton").visible)
	_shot("s0_title")
	await _press("new")
	_check("then the Day 1 card", town.is_open("DayCard") and town.get_node("%DayNumber").text == "1")
	await _press("ok")
	_check("Day 1 opens on the VS screen vs Tony, no Back", town.is_open("Vs")
			and town.get_node("%VsRivalName").text == "Tony" and not town.get_node("%VsBack").visible)
	_shot("s1_vs_tony")
	await _press(true)
	await _start_duel()
	_check("Day 1 is Tony, ROUND 1, town hidden", main.duel.enemy_def.id == "tony" and ui.round_number == 1 and not town.visible)
	await _finish(true)
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	_check("results show the starter purse", town.is_open("Results") and "+100 Tips" in _text("%ResultsLines"))
	_shot("s2_results")
	await _press("ok")
	await _skip_level_ups()
	_check("Day 2 card", town.is_open("DayCard") and town.get_node("%DayNumber").text == "2")
	await _press("ok")
	_check("then the street with the HUD", town.is_open("Street") and town.get_node("%Hud").visible and main.run.tips == 100)
	_shot("s3_street")

	await _click(town.get_node("%HotMarket").get_global_rect().get_center())
	await _wait(0.4)
	_check("clicking the Market building opens the Market", town.is_open("Market") and town.get_node("%Door").visible)
	_check("Market shows 5 cards with prices", town.get_node("%MarketCards").get_children()
			.filter(func(n: Node) -> bool: return n is Button).size() == 5 and "Tips" in _text("%MarketCards"))
	_shot("s4_market")
	var deck_before: int = main.run.deck.size()
	await _press("card:0")
	_check("buying adds the card and spends Tips", main.run.deck.size() == deck_before + 1 and main.run.tips < 100)
	await _click(town.get_node("%Door").get_global_rect().get_center())
	await _wait(0.4)
	_check("the door goes back to the street", town.is_open("Street"))

	await _press("books")
	_check("Bookshop is its own screen", town.is_open("Bookshop"))
	_shot("s4b_bookshop")
	await _press("back")
	await _press("practice")
	_check("Practice Kitchen is its own screen", town.is_open("Practice"))
	await _press("back")
	await _press("board")
	_check("the notice board shows Bruno's poster", town.is_open("Poster") and town.get_node("%PosterName").text == GameDB.enemy("bruno").name)
	await _press("back")

	await _press("arena")
	_check("the Arena opens on the lobby, Championship locked", town.is_open("Lobby") and town.get_node("%LobbyChampionship").disabled)
	_shot("s5_lobby")
	await _press("duel")
	_check("the duel board shows 3 posters", town.is_open("Board") and town.get_node("%BoardPosters").get_child_count() == 3
			and "EASY" in _text("%BoardPosters") and "HARD" in _text("%BoardPosters"))
	_shot("s5b_board")
	var offer: Dictionary = main.season.arena_offers()[2]
	await _press(2)
	_check("VS shows the Hard rival with Back", town.is_open("Vs") and town.get_node("%VsBack").visible)
	await _press(true)
	await _start_duel("s5c_vs_intro_grunt")
	_check("the Hard rival is scaled up", main.duel.enemy_def.id == offer.enemy
			and main.duel.enemy.max_confidence > main.season.enemy_def(offer).confidence)
	var tips: int = main.run.tips
	await _finish(false)
	_check("a free-day loss says Continue", ui.get_node("%RestartButton").text == "Continue")
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	_check("results show the lost Tips", town.is_open("Results") and "lost duel" in _text("%ResultsLines"))
	_shot("s6_defeat")
	await _press("ok")
	await _skip_level_ups()
	await _press("ok")
	_check("the run goes on: street on Day 3, a Hard loss costs 15% of the Tips", town.is_open("Street") and main.season.day == 3
			and main.run.tips == tips - floori(tips * main.season.hard_loss_tips_fraction))
	tips = main.run.tips

	main.queue_free()
	await _wait(0.3)
	await _boot()
	_check("reloading offers Continue", town.is_open("Title") and town.get_node("%ContinueButton").visible)
	_shot("s7_continue")
	await _press("continue")
	await _press("ok")
	_check("Continue returns to Day 3 with the same Tips", town.is_open("Street") and main.season.day == 3 and main.run.tips == tips)

	main.season.day = 7
	await _press("arena")
	await _press("duel")
	await _press(0)
	await _press(true)
	await _start_duel()
	await _finish(true)
	await _click(ui.get_node("%RestartButton").get_global_rect().get_center())
	await _wait(0.5)
	await _press("ok")
	await _skip_level_ups()
	_check("Day 8 card", town.is_open("DayCard") and town.get_node("%DayNumber").text == "8")
	await _press("ok")
	_check("Championship day: lobby with the Daily Duel closed, no door", town.is_open("Lobby")
			and town.get_node("%LobbyDuel").disabled and not town.get_node("%Door").visible)
	_shot("s8_championship_lobby")
	await _press("championship")
	_check("the bracket shows 5 rounds, round 1 lit", town.is_open("Bracket") and town.get_node("%BracketRow").get_child_count() == 5)
	_shot("s9_bracket")
	await _press("fight")
	_check("then VS round 1 without Back", town.is_open("Vs") and not town.get_node("%VsBack").visible)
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
	town = main.get_node("Town")
	await _wait(0.8)


func _press(value: Variant) -> void:
	town.press(value)
	await _wait(0.4)


## Level-up picks and card rewards that may sit between screens: take the first / skip.
func _skip_level_ups() -> void:
	for _i in 6:
		if town.is_open("LevelUp"):
			town.press(0)
		elif town.is_open("Picker"):
			town.press(-1)
		else:
			return
		await _wait(0.4)


## All label text under a town node.
func _text(node: String) -> String:
	var out := ""
	for l in town.get_node(node).find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out


## Recipe Book → Start, then wait for the VS screen and countdown to hand over input.
func _start_duel(shot := "") -> void:
	await _click(ui.get_node("%StartButton").get_global_rect().get_center())
	var t0 := Time.get_ticks_msec()
	if shot != "":
		while not ui.get_node("%VsIntro").visible and Time.get_ticks_msec() - t0 < 5000:
			await _wait(0.05)
		await _wait(0.6)
		_check("the duel's VS intro draws the rolled rival", ui.get_node("%VsIntro/Clip/RightPic").visible)
		_shot(shot)
	while (ui._busy or main.duel.phase != "player") and Time.get_ticks_msec() - t0 < 15000:
		await _wait(0.1)


func _finish(win: bool) -> void:
	main.duel._lose_confidence("enemy" if win else "player", 999, "pressure")
	main.duel.changed.emit()
	var t0 := Time.get_ticks_msec()
	while not ui.get_node("%EndBox").is_visible_in_tree() and Time.get_ticks_msec() - t0 < 12000:
		await _wait(0.1)
	_check("result overlay shows (%s)" % ("win" if win else "loss"), ui.get_node("%Overlay").visible)
	if not win:
		_shot("s6a_duel_defeat")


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
