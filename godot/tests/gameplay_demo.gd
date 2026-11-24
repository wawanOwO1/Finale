extends SceneTree
## Plays one full duel through the real UI (simulated mouse: drags, Serve, End Turn) for a gameplay
## video. The player's moves come from RivalAI playing Apis's side. A drawn cursor shows the input.
## Record with Godot's Movie Maker (needs a window, not --headless):
##   godot --path godot --resolution 1920x1080 --fixed-fps 60 --write-movie <out.avi> --script res://tests/gameplay_demo.gd

## Stop after this many player turns even if the duel is not over.
const MAX_TURNS := 14

var main: Node
var ui: Node
var cursor: Polygon2D
var _me: AiProfile


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	var keeper: AlmanacKeeper = main.get_node("AlmanacKeeper")
	keeper.save_path = OS.get_user_data_dir().path_join("almanac_demo.save")
	DirAccess.remove_absolute(keeper.save_path)
	root.add_child(main)
	_make_cursor()
	_me = AiProfile.new()
	_me.w_attack = 1.0
	_me.w_defend = 0.6
	_me.w_patience = 0.3
	_me.w_debuff = 0.6
	_run()


func _run() -> void:
	ui = main.get_node("DuelUI")
	await _wait(1.5)
	# Recipe Book → start the duel.
	await _click(ui.get_node("%StartButton").get_global_rect().get_center(), 0.6)
	# VS screen + countdown + FIGHT!
	await _wait(1.0)
	var t1 := 0.0
	while (main.duel == null or ui._locked()) and t1 < 20.0:
		await _wait(0.1)
		t1 += 0.1
	await _wait(0.6)
	var duel: Duel = main.duel
	var turns := 0
	while not duel.over() and turns < MAX_TURNS:
		turns += 1
		await _player_turn(duel)
		if duel.over():
			break
		await _click(ui.get_node("%EndTurn").get_global_rect().get_center(), 0.3)
		await _wait(0.5)
		# Rival turn (the first one at normal speed, then held Space = x3), then YOUR TURN.
		if turns > 1:
			_space(true)
		var t0 := 0.0
		while not duel.over() and t0 < 60.0 and (duel.phase != "player" or ui.director.running):
			await _real_wait(0.1)
			t0 += 0.1
		_space(false)
		await _settle(duel)
		await _wait(0.4)
	# Finish cutscene, announcer, result screen.
	var t := 0.0
	while not ui.get_node("%Overlay").visible and t < 15.0:
		await _wait(0.1)
		t += 0.1
	await _wait(3.0)
	quit()


func _player_turn(duel: Duel) -> void:
	for _i in RivalAI.MAX_STEPS:
		await _settle(duel)
		if duel.over():
			return
		var a := RivalAI.choose(duel, "player", _me)
		match a.kind:
			"place":
				var v := _view(a.uid)
				if v == null:
					return
				await _drag(_card_point(v), ui._cols[a.station].get_global_rect().get_center())
			"technique":
				var v := _view(a.uid)
				if v == null:
					return
				await _drag(_card_point(v), Vector2(960, 330))
			"serve":
				var b := _serve_button(a.station)
				if b == null:
					return
				await _click(b.get_global_rect().get_center(), 0.35)
				# The dish reveal runs first; a Chef's Flow pick may open after it.
				await _wait(2.2)
			_:
				return
		await _wait(0.45)
	await _settle(duel)


## Wait until the UI takes input again (drag animation, dish reveal, Signature cutscene),
## answering a Chef's Flow pick whenever one is open.
func _settle(duel: Duel) -> void:
	var t := 0.0
	while (ui._locked() or ui.get_node("%FlowPick").visible) and not duel.over() and t < 20.0:
		if ui.get_node("%FlowPick").visible:
			await _pick(duel)
		await _real_wait(0.1)
		t += 0.1
	await _wait(0.15)


func _pick(duel: Duel) -> void:
	await _wait(1.0)
	var offer := duel.kitchen("player").offer
	if offer.is_empty():
		return
	var want: String = RivalAI.pick_modifier(duel, offer, "player", _me).id
	var cards := ui.get_node("%FlowChoices").get_children()
	var idx := 0
	for i in offer.size():
		if offer[i].id == want:
			idx = i
	await _click((cards[mini(idx, cards.size() - 1)] as Control).get_global_rect().get_center(), 0.6)
	await _wait(0.5)


func _space(down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = down
	Input.parse_input_event(e)


func _view(uid: int) -> CardView:
	for v: CardView in ui._views:
		if v.card.uid == uid:
			return v
	return null


func _serve_button(station: int) -> Button:
	for b in ui._cols[station].find_children("*", "Button", true, false):
		if (b as Button).text.to_lower().begins_with("serve"):
			return b
	return null


func _card_point(v: CardView) -> Vector2:
	var r := v.visual_rect()
	return r.position + Vector2(r.size.x / 2.0, r.size.y * 0.3)


func _make_cursor() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	root.add_child(layer)
	cursor = Polygon2D.new()
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 30), Vector2(8, 23), Vector2(14, 36),
			Vector2(20, 33), Vector2(14, 21), Vector2(24, 21)])
	var outline := Polygon2D.new()
	outline.polygon = pts
	outline.color = Color.BLACK
	outline.scale = Vector2(1.2, 1.2)
	outline.position = Vector2(-2, -3)
	cursor.add_child(outline)
	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = Color.WHITE
	cursor.add_child(fill)
	cursor.position = Vector2(1400, 700)
	layer.add_child(cursor)


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _real_wait(t: float) -> void:
	await create_timer(t, true, false, true).timeout


func _move(p: Vector2) -> void:
	cursor.position = p
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await process_frame


## Glide the drawn cursor (and the real input) to p over `time` seconds.
func _glide(p: Vector2, time: float) -> void:
	var from := cursor.position
	var steps := maxi(2, int(time * 60))
	for i in range(1, steps + 1):
		var k := float(i) / steps
		await _move(from.lerp(p, k * k * (3.0 - 2.0 * k)))


func _button(p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	cursor.scale = Vector2(0.85, 0.85) if pressed else Vector2.ONE
	await process_frame


func _click(p: Vector2, glide := 0.4) -> void:
	await _glide(p, glide)
	await _wait(0.12)
	await _button(p, true)
	await _wait(0.06)
	await _button(p, false)


func _drag(from: Vector2, to: Vector2) -> void:
	await _glide(from, 0.4)
	await _wait(0.25)
	await _button(from, true)
	await _glide(to, 0.45)
	await _wait(0.1)
	await _button(to, false)
