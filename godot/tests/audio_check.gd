extends SceneTree
## Headless audio wiring check: every file loads, menu/battle loop, duel events play SFX.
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
	for k in ["menu", "battle"]:
		_check("music %s loops" % k, audio.MUSIC[k].loop)
	for k in audio.SFX:
		_check("sfx %s loaded" % k, audio.SFX[k] is AudioStream and audio.SFX[k].get_length() > 0.0)
	for k in audio.EVENTS:
		var ev: SfxEvent = audio.EVENTS[k]
		_check("event %s has layers" % k, ev.layers.size() > 0)
		for l: SfxLayer in ev.layers:
			_check("event %s: every take loads" % k, l.streams.size() > 0 and l.streams.all(
				func(st: AudioStream) -> bool: return st != null and st.get_length() > 0.0))

	# The Combo Stack ladder is the major scale, climbing on by octaves past the 7th card.
	var note: SfxEvent = audio.EVENTS["stack_note"]
	_check("ladder: 1st card = do", note.ladder_semitones(0) == 0.0)
	_check("ladder: 3rd card = mi", note.ladder_semitones(2) == 4.0)
	_check("ladder: 8th card = do an octave up", note.ladder_semitones(7) == 12.0)
	_check("ladder: 12th card = sol an octave up", note.ladder_semitones(11) == 19.0)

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

	# Normal rival -> battle theme + Round start.
	var duel := Duel.new(GameDB.deck("dev"), GameDB.enemy("tony"), GameDB.book_recipes(GameDB.ALL_BOOKS), {seed = 7, combo = true})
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
		_check("card -> lands with a slap", _event_playing(audio, "card_place"))
		_check("ingredient -> chopping", _event_playing(audio, "chop"))
		_check("ingredient on the Counter -> stack note", _layer_playing(audio, "stack_note", 0))
		# Note layers follow the ladder exactly (no random pitch on a musical note).
		var pitch := _note_pitch(audio)
		_check("1st card rings the base note", is_equal_approx(pitch, 1.0))
		# Fake a 3rd card on the Counter: the stack's size picks the step.
		var k: Kitchen = duel.kitchen("player")
		k.stack(0).append(k.stack(0)[0])
		k.stack(0).append(k.stack(0)[0])
		_stop_all(audio)
		audio._event_ms.clear()
		duel.card_played.emit("player", k.stack(0)[0])
		_check("3rd card rings mi (4 semitones up)", is_equal_approx(_note_pitch(audio), pow(2.0, 4.0 / 12.0)))
		k.stack(0).resize(1)
		duel.serve()
		_check("serve -> pot", _playing(audio, "pot"))
		await create_timer(0.3).timeout
		_check("serve -> bell", _playing(audio, "bell"))
	duel.end_turn(); duel.run_enemy_turn()
	_check("new turn -> turn change", _playing(audio, "turn"))
	_check("new turn -> card draw", _playing(audio, "card_draw"))
	duel.confidence_lost.emit("enemy", 5, "pressure")
	_check("confidence lost -> hit", _event_playing(audio, "hit"))
	_check("small hit -> no boom layer", not _layer_playing(audio, "hit", 3))
	_stop_all(audio)
	audio._event_ms.clear()
	duel.confidence_lost.emit("enemy", 40, "pressure")
	_check("big hit -> boom layer", _layer_playing(audio, "hit", 3))
	# Random pitch: ten plays of the chop do not all land on one pitch.
	var pitches := {}
	for i in 10:
		_stop_all(audio)
		audio._event_ms.clear()
		audio.play_event("chop")
		for v: AudioStreamPlayer in audio._voices:
			if v.playing:
				pitches[snappedf(v.pitch_scale, 0.001)] = true
	_check("chop pitch is randomized", pitches.size() > 3)
	duel.duel_ended.emit("player")
	_check("win -> victory music", audio._music_key == "victory")
	_check("win -> round won sfx", _playing(audio, "round_won"))
	# Continue: the victory song fades away under the menu song; quick changes leave exactly one song.
	await create_timer(0.7).timeout
	audio.play_music("menu", 0.3)
	_check("Continue: both songs play during the fade", _songs(audio) == 2)
	await create_timer(0.5).timeout
	_check("Continue: only the menu song is left", _songs(audio) == 1 and _loudest(audio) == audio.MUSIC["menu"])
	for key in ["battle", "victory", "", "game_over", "menu", "battle"]:
		audio.play_music(key, 0.2)
		await process_frame
	await create_timer(0.5).timeout
	_check("six quick changes leave one song at full volume", _songs(audio) == 1 and _loudest(audio) == audio.MUSIC["battle"])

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

	# Boss rival -> no battle theme, boss sting.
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


## Any layer of a layered event is sounding.
func _event_playing(audio: Node, key: String) -> bool:
	for i in audio.EVENTS[key].layers.size():
		if _layer_playing(audio, key, i):
			return true
	return false


func _layer_playing(audio: Node, key: String, layer: int) -> bool:
	var streams: Array[AudioStream] = audio.EVENTS[key].layers[layer].streams
	for v: AudioStreamPlayer in audio._voices:
		if v.playing and v.stream in streams:
			return true
	return false


## Pitch of the stack note's first (glockenspiel) layer, or NAN.
func _note_pitch(audio: Node) -> float:
	var streams: Array[AudioStream] = audio.EVENTS["stack_note"].layers[0].streams
	for v: AudioStreamPlayer in audio._voices:
		if v.playing and v.stream in streams:
			return v.pitch_scale
	return NAN


func _songs(audio: Node) -> int:
	return audio._music.filter(func(p: AudioStreamPlayer) -> bool: return p.playing).size()


## The song at full volume (null = none).
func _loudest(audio: Node) -> AudioStream:
	for p: AudioStreamPlayer in audio._music:
		if p.playing and is_equal_approx(p.volume_linear, 1.0):
			return p.stream
	return null


func _stop_all(audio: Node) -> void:
	for v: AudioStreamPlayer in audio._voices:
		v.stop()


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
