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
	town.vs(offers[1], true)
	await _show("Vs", "t06_vs")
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
	var shown: Array[Dictionary] = []
	for o in season.card_offer(GameDB.enemy("tony")):
		shown.append({card = o.card, ribbon = "From Tony's kitchen" if o.kitchen else ""})
	town.pick_card("Pick a card", "Add one to your deck, or skip", shown)
	await _wait(0.3)
	# Hover the middle card: it pops up and the light pillar comes on behind it.
	var cards: Node = town.get_node("%PickerCards")
	(cards.get_child(mini(1, cards.get_child_count() - 1)) as Button).mouse_entered.emit()
	await _show("Picker", "t11_card_picker")
	town.poster()
	await _show("Poster", "t12_poster")
	town.bracket(season.championship_rounds(), 1)
	await _show("Bracket", "t13_bracket")
	town.end_screen(true, PackedStringArray(["Days: 8  ·  Wins 11, losses 1", "Level 4  ·  1240 Tips earned",
			"Championship round reached: 5 of 5"]))
	await _show("EndScreen", "t14_end_screen")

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


func _wait(t: float) -> void:
	await create_timer(t).timeout
