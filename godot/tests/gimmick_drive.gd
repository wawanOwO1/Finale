extends SceneTree
## Rival gimmick HUD (LEVEL_DESIGN.md §3) in the real game: Marco's Showtime glow on his face-down
## Station, Bruno's flare countdown and his phase-2 callout. Saves screenshots.
## Run (needs a window, not --headless):
##   godot --path godot --resolution 1600x900 --script res://tests/gimmick_drive.gd -- <out_dir>

var out_dir := ""
var failures := 0
var main: Node
var ui: DuelUI


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	main.use_course = false
	main.enemy_id = "marco"
	var keeper: AlmanacKeeper = main.get_node("AlmanacKeeper")
	keeper.save_path = out_dir.path_join("almanac_gimmick.save")
	DirAccess.remove_absolute(keeper.save_path)
	root.add_child(main)
	ui = main.get_node("DuelUI")
	await _wait(0.6)
	await _start()
	var d: Duel = main.duel
	d.kitchen("enemy").stack(0).append(CardInstance.new(99001, GameDB.card("pasta")))
	d.kitchen("enemy").stack(0).append(CardInstance.new(99002, GameDB.card("tomatoSauce")))
	d.held_turns[0] = 1
	d.changed.emit()
	await _wait(0.3)
	var labels: Array = ui.get_node("%RivalStations").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check("Marco's held Station shows SHOWTIME!", labels.has("SHOWTIME!"))
	_check("no flare countdown for Marco", not ui.get_node("%RivalGimmick").visible)
	_shot("g1_showtime")

	main.enemy_id = "bruno"
	main._start_duel()
	await _wait(0.6)
	await _start()
	d = main.duel
	_check("Bruno shows the flare countdown", ui.get_node("%RivalGimmick").visible and ui.get_node("%RivalGimmick").text == "Flare in 2")
	_shot("g2_flare")
	d._lose_confidence("enemy", d.enemy.max_confidence / 2 + 1, "pressure")
	await _wait(0.4)
	_check("phase 2 shows SERIOUS", ui.get_node("%RivalGimmick").text == "SERIOUS")
	_check("phase 2 callout toast", ui.get_node("%Toast").visible and "GETS SERIOUS" in ui.get_node("%ToastLabel").text)
	_shot("g3_phase2")
	print("GIMMICK DRIVE: %s" % ("all checks passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


## Recipe Book → Start, then wait until the player can act.
func _start() -> void:
	ui.get_node("%StartButton").pressed.emit()
	var t0 := Time.get_ticks_msec()
	while (ui._busy or main.duel.phase != "player") and Time.get_ticks_msec() - t0 < 15000:
		await _wait(0.1)


func _check(label: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", label])


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
