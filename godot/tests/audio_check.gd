extends SceneTree
## Headless audio wiring check: every file loads, menu/deck/battle loop, duel events play SFX.
## Run:  godot --headless --path godot --script res://tests/audio_check.gd

var failures := 0


func _initialize() -> void:
	await process_frame
	var audio: Node = root.get_node_or_null("Audio")
	_check("Audio autoload exists", audio != null)
	if audio == null:
		return _end()
	for k in audio.MUSIC:
		_check("music %s loaded" % k, audio.MUSIC[k] is AudioStreamMP3)
	for k in ["menu", "deck", "battle"]:
		_check("music %s loops" % k, audio.MUSIC[k].loop)
	for k in audio.SFX:
		_check("sfx %s loaded" % k, audio.SFX[k] is AudioStream and audio.SFX[k].get_length() > 0.0)

	# Any button clicks, once, even when it leaves and re-enters the tree.
	var btn := Button.new()
	root.add_child(btn)
	root.remove_child(btn)
	root.add_child(btn)
	btn.pressed.emit()
	_check("button -> ui click", _playing(audio, "ui_click"))
	_check("button hooked once", btn.pressed.get_connections().size() == 1)
	btn.queue_free()

	# Hovering a hand card flicks once; a sweep across cards inside the throttle does not repeat.
	audio.card_hover()
	audio.card_hover()
	var flicks := 0
	for v: AudioStreamPlayer in audio._voices:
		if v.playing and v.stream == audio.SFX["card_draw"]:
			flicks += 1
	_check("card hover -> one flick (throttled)", flicks == 1)

	# Normal rival -> Battle_Theme + Round start.
	var duel := Duel.new(GameDB.deck("dev"), GameDB.enemy("tony"), GameDB.book_recipes(GameDB.ALL_BOOKS), {seed = 7})
	audio.bind(duel)
	_check("normal duel plays battle theme", audio._music_key == "battle")
	_check("round start sfx", _playing(audio, "round_start"))
	_check("opening hand -> card draw", _playing(audio, "card_draw"))
	var ing := -1
	for c in duel.hand:
		if c.def.is_ingredient():
			ing = c.uid
			break
	if ing >= 0:
		duel.play(ing)
		_check("ingredient -> chopping", _playing(audio, "chop"))
		duel.serve()
		_check("serve -> pot", _playing(audio, "pot"))
		await create_timer(0.3).timeout
		_check("serve -> bell", _playing(audio, "bell"))
	duel.end_turn(); duel.run_enemy_turn()
	_check("new turn -> turn change", _playing(audio, "turn"))
	_check("new turn -> card draw", _playing(audio, "card_draw"))
	duel.confidence_lost.emit("enemy", 5, "pressure")
	_check("confidence lost -> hit", _playing(audio, "hit"))
	duel.duel_ended.emit("player")
	_check("win -> victory music", audio._music_key == "victory")
	_check("win -> round won sfx", _playing(audio, "round_won"))

	# Chef's Flow offer and a Serve that hits the rival's weakness have their own sounds.
	var choices: Array[ModifierDef] = []
	duel.flow_offer.emit("player", choices)
	_check("flow offer -> chime", _playing(audio, "flow_offer"))
	duel.cuisine_reacted.emit("player", null, "weak")
	_check("weak spot -> hit", _playing(audio, "weak_hit"))
	duel.cuisine_reacted.emit("enemy", null, "weak")
	_check("rival's weak spot is silent", _count(audio, "weak_hit") == 1)

	# FX cues name their sound: every key must exist (fx_check.gd plays them for real).
	for f in DirAccess.get_files_at("res://data/fx"):
		if f.ends_with(".tres"):
			var cue: FxCue = load("res://data/fx/" + f)
			_check("fx %s: sfx '%s' is registered" % [f, cue.sfx], cue.sfx == "" or audio.SFX.has(cue.sfx))

	# Balance: no key may be left much louder than the rest (see GAIN_DB).
	_check("every GAIN_DB key is a real SFX", audio.GAIN_DB.keys().all(func(k: String) -> bool: return audio.SFX.has(k)))
	audio.sfx("card_draw")
	_check("gain is applied on top of the volume", _volume(audio, "card_draw") == audio.GAIN_DB["card_draw"])

	# Boss rival -> no Battle_Theme, boss sting.
	var boss_def: EnemyDef = GameDB.enemy("tony").duplicate()
	boss_def.boss = true
	audio.bind(Duel.new(GameDB.deck("starter"), boss_def, GameDB.book_recipes(["basics"]), {seed = 3}))
	_check("boss duel skips battle theme", audio._music_key == "")
	_check("boss sting", _playing(audio, "boss"))
	_end()


func _playing(audio: Node, key: String) -> bool:
	for v: AudioStreamPlayer in audio._voices:
		if v.playing and v.stream == audio.SFX[key]:
			return true
	return false


func _count(audio: Node, key: String) -> int:
	var n := 0
	for v: AudioStreamPlayer in audio._voices:
		if v.playing and v.stream == audio.SFX[key]:
			n += 1
	return n


func _volume(audio: Node, key: String) -> float:
	for v: AudioStreamPlayer in audio._voices:
		if v.playing and v.stream == audio.SFX[key]:
			return v.volume_db
	return NAN


func _check(what: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + what)


func _end() -> void:
	print("audio_check: %s" % ("PASS" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)
