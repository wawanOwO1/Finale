extends SceneTree
## Screenshot gallery of every town screen (TownView), for checking the pixel art against the canvas
## pages in art/canvas/town_screens.html. Opens each screen straight from code with a fresh run's data
## (no clicks) and saves <out_dir>/t<NN>_<screen>.png. Checks only that each screen opens.
## Run (needs a window, not --headless):
##   godot --path godot --resolution 1600x900 --script res://tests/town_gallery.gd -- <out_dir>

var out_dir := ""
var failures := 0
var main: Node
var town: TownView


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var save_path := out_dir.path_join("town_gallery_run.save")
	DirAccess.remove_absolute(save_path)
	main = load("res://scenes/main.tscn").instantiate()
	var sd: SeasonDirector = main.get_node("SeasonDirector")
	sd.save_path = save_path
	sd.run_seed = 5
	var keeper: AlmanacKeeper = main.get_node("AlmanacKeeper")
	keeper.save_path = out_dir.path_join("town_gallery_almanac.save")
	root.add_child(main)
	town = main.get_node("Town")
	await _wait(0.8)

	await _show("Title", "t01_title")
	town.press("new")
	await _wait(0.4)
	town.press("diner")
	await _wait(0.4)
	var season: Season = main.season
	town.season = season
	town.day_card(2)
	await _show("DayCard", "t02_day_card")
	town.street()
	await _show("Street", "t03_street")
	town.lobby()
	await _show("Lobby", "t04_lobby")
	var offers: Array[Dictionary] = season.arena_offers()
	town.board(offers)
	await _show("Board", "t05_board")
	town.kitchens(GameDB.starter_kitchens())
	await _show("Kitchens", "t06_kitchens")
	town.results(true, "Tony", {tips = 100, xp = 35})
	await _show("Results", "t06b_results")
	town.market()
	await _show("Market", "t07_market")
	town.bookshop()
	await _show("Bookshop", "t08_bookshop")
	town.practice()
	await _show("Practice", "t09_practice")
	town.level_up(2, season.level_up_offer(), "")
	await _show("LevelUp", "t10_level_up")
	_luxe("LevelUp", await _moves("t10b_level_up_later", 1.0))
	var shown: Array[Dictionary] = []
	for o in season.card_offer(GameDB.enemy("tony")):
		shown.append({card = o.card, ribbon = "From Tony's kitchen" if o.kitchen else ""})
	town.pick_card("Pick a card", "Add one to your deck, or skip", shown)
	await _wait(0.3)
	# Hover the middle card: it pops up and the light pillar comes on behind it.
	var cards: Node = town.get_node("%PickerCards")
	(cards.get_child(mini(1, cards.get_child_count() - 1)) as Button).mouse_entered.emit()
	await _show("Picker", "t11_card_picker")
	var idle: Control = cards.get_child(0).find_child("Holder", true, false)
	var y0 := idle.position.y
	await _wait(0.6)
	var bobbed := not is_equal_approx(idle.position.y, y0) and is_zero_approx(fposmod(idle.position.y - y0, 3.0))
	_report("idle picker card bobs on the 3 px grid", bobbed)
	town.poster()
	await _show("Poster", "t12_poster")
	town.bracket(season.championship_rounds(), 1)
	await _show("Bracket", "t13_bracket")
	town.end_screen(true, PackedStringArray(["Days: 8  ·  Wins 11, losses 1", "Level 4  ·  1240 Tips earned",
			"Championship round reached: 5 of 5"]))
	await _show("EndScreen", "t14_end_screen")
	_luxe("EndScreen", await _moves("t14b_end_screen_later", 1.0))
	var end_fx: LuxeFx = town.get_node("%EndScreen").get_node("LuxeFx")
	town.street()
	await _wait(0.1)
	_report("luxe FX stops and frees its confetti when the screen closes", not end_fx.is_processing() and end_fx._bits.is_empty())

	DirAccess.remove_absolute(save_path)
	print("TOWN GALLERY: %s" % ("all screens opened" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


func _show(screen: String, shot: String) -> void:
	await _wait(0.45)
	var ok := town.is_open(screen)
	if not ok:
		failures += 1
	print("%s  %s opens" % ["PASS" if ok else "FAIL", screen])
	root.get_texture().get_image().save_png(out_dir.path_join(shot + ".png"))


func _report(what: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


## The luxe FX of `screen` is running and has confetti, and the picture moved.
func _luxe(screen: String, moved: bool) -> void:
	var fx: LuxeFx = town.get_node("%" + screen).get_node("LuxeFx")
	_report("%s luxe FX keeps moving" % screen, moved and fx.is_processing() and fx._bits.size() > 0)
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


func _wait(t: float) -> void:
	await create_timer(t).timeout
