extends Node
## Autoload "Audio": music + SFX. Listens to Duel signals (GDD §9: the logic never knows).
## Files live in res://audio/music and res://audio/sfx; names match the game state they play on.
##   Audio.play_music("battle")   Audio.sfx("bell")   Audio.bind(duel)

const MUSIC := {
	## Title and every screen between duels (street, shops, Recipe Book).
	menu = preload("res://audio/music/Main_Menu_03.mp3"),
	## Normal duels only. Boss / grand final gets its own theme later.
	battle = preload("res://audio/music/Battle_02_Theme.mp3"),
	victory = preload("res://audio/music/Clear_Victory.mp3"),
	game_over = preload("res://audio/music/Game_Over_Smile.mp3"),
}

const SFX := {
	boss = preload("res://audio/sfx/Boss appearance sting.mp3"),
	buff = preload("res://audio/sfx/Buff applied.mp3"),
	debuff = preload("res://audio/sfx/Debuff applied.mp3"),
	burn = preload("res://audio/sfx/Burn status applied.mp3"),
	poison = preload("res://audio/sfx/Poison status applied.mp3"),
	stun = preload("res://audio/sfx/Stun or freeze.mp3"),
	bell = preload("res://audio/sfx/Cooking bell ding.mp3"),
	pot = preload("res://audio/sfx/Ingredient added to a pot.mp3"),
	round_start = preload("res://audio/sfx/Round start.mp3"),
	round_won = preload("res://audio/sfx/Round won.mp3"),
	signature = preload("res://audio/sfx/Signature Dish activation.mp3"),
	timer = preload("res://audio/sfx/Timer running out warning.mp3"),
	turn = preload("res://audio/sfx/Turn change.mp3"),
	## Rendered with Lumina SFX (offline generator; CC0 source recordings, no credit required).
	ui_click = preload("res://audio/sfx/UI click.ogg"),
	card_draw = preload("res://audio/sfx/Card draw.ogg"),
	## Big moments, also from Lumina SFX (layered, compressed, normalised to their role's loudness).
	## Most are played by an FxCue (data/fx/*.tres, "Sound" group) so they land with the screen FX.
	perfect_serve = preload("res://audio/sfx/Perfect serve.ogg"),
	burnt_serve = preload("res://audio/sfx/Burnt serve.ogg"),
	big_hit = preload("res://audio/sfx/Big hit.ogg"),
	signature_boom = preload("res://audio/sfx/Signature boom.ogg"),
	ko_finish = preload("res://audio/sfx/KO finish.ogg"),
	lose_sting = preload("res://audio/sfx/Lose sting.ogg"),
	vs_slam = preload("res://audio/sfx/VS slam.ogg"),
	flow_offer = preload("res://audio/sfx/Flow offer.ogg"),
	weak_hit = preload("res://audio/sfx/Weak spot hit.ogg"),
}

## Layered events (SfxEvent, data/sfx/*.tres): several takes per layer, random pitch per play.
## Layers are earshot renders (MIT tool, sounds free for any use, no credit) in audio/sfx/layers/.
## Tune levels, pitch spread and the combo ladder in the .tres, in the Inspector.
const EVENTS := {
	card_place = preload("res://data/sfx/card_place.tres"),
	stack_note = preload("res://data/sfx/stack_note.tres"),
	chop = preload("res://data/sfx/chop.tres"),
	sizzle = preload("res://data/sfx/sizzle.tres"),
	hit = preload("res://data/sfx/hit.tres"),
}

## Volume balance per key, dB on top of the caller's volume. Measured as the RMS of the audible
## part of each file (ffmpeg silenceremove + astats) against its role:
## frequent small sounds sit near -29 dB, status / turn sounds near -27, big moments near -21.
## Change a number here to rebalance one sound without touching the file.
const GAIN_DB := {
	card_draw = -15.0,  # file is dense and loud (-13 dB RMS); five of them play per hand
	ui_click = -4.0,
	pot = 6.0,
	burn = -3.0,  # loudest of the old set (-17 dB RMS)
	poison = 8.0,
	stun = 6.0,
	timer = 8.0,
}

## Status id -> SFX key. Anything else uses buff / debuff.
const STATUS_SFX := {
	burnt = "burn",
	spicy = "poison",
}

## Tracks that repeat (set here too, so a stale import cache cannot break it).
const LOOPING: PackedStringArray = ["menu", "battle"]
## Enough for a rival turn (chops, pot, hits) plus a five-card draw without stealing voices.
const VOICES := 12
const FADE := 0.6
## Coach focus (set_music_focus): the Music bus's low-pass cutoff and the dB it drops at full focus.
## The effects are in default_bus_layout.tres, off until focus rises.
const FOCUS_CUTOFF_HZ := 650.0
const FOCUS_DB := 7.0
## Card draw: one flick per card, up to DRAW_MAX, spaced DRAW_GAP seconds apart.
const DRAW_MAX := 5
## Hovering a hand card (card_hover): softer than a draw, and at most one per HOVER_GAP_MS.
const HOVER_DB := -3.0
const HOVER_GAP_MS := 60
const DRAW_GAP := 0.07 # Same stagger as the hand's deal-in (duel_ui.gd); each flick is 0.15 s so they stay distinct.

## The rival's card sounds sit this many dB under the player's.
const RIVAL_DB := -5.0
## Losing this share of max Confidence at once is a full-intensity hit (FxDirector's big hit is 0.25).
const HIT_FULL := 0.25

## Three players: one song in, and up to two still fading out.
var _music: Array[AudioStreamPlayer] = []
var _music_key := ""
var _voices: Array[AudioStreamPlayer] = []
var _fade_tw: Tween
var _last_hover_ms := -1000
## play_event bookkeeping: last play per event (cooldown), last take per layer (no repeats).
var _event_ms := {}
var _last_take := {}
var _duck_tw: Tween
var _music_bus_db := 0.0
## Each bus's own level before the player's volume (set_volume).
var _bus_db := {}
var _duel: Duel
## SFX and event keys that stay silent. Empty in the game; the trailer recording fills it so only the
## edit's own song is musical (tests/trailer).
var muted_keys: PackedStringArray = []

## Every SFX or event key as it plays (after muted_keys), for recordings and tests.
signal sound_played(key: String)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in LOOPING:
		MUSIC[k].loop = true
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		add_child(p)
		_music.append(p)
	for i in VOICES:
		var v := AudioStreamPlayer.new()
		v.bus = &"SFX"
		add_child(v)
		_voices.append(v)
	# Every button in the game clicks, including ones built later (book pages, Flow offers).
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.pressed.is_connected(_on_button_pressed):
		n.pressed.connect(_on_button_pressed)


func _on_button_pressed() -> void:
	sfx("ui_click")


## Crossfade to a MUSIC key over `fade` seconds ("" = only fade out). Same key again keeps playing.
## Every other song fades from the volume it has right now and stops, so quick changes never leave one behind.
func play_music(key: String, fade := FADE) -> void:
	if key == _music_key:
		return
	_music_key = key
	if _fade_tw and _fade_tw.is_valid():
		_fade_tw.kill()
	var nxt: AudioStreamPlayer = null
	if key != "":
		# A free player, or the quietest one when all are still fading.
		nxt = _music[0]
		for p in _music:
			if not p.playing:
				nxt = p
				break
			if p.volume_linear < nxt.volume_linear:
				nxt = p
		nxt.stop()
	_fade_tw = create_tween().set_parallel()
	_fade_tw.tween_interval(fade)
	for p in _music:
		if p != nxt and p.playing:
			_fade_tw.tween_property(p, "volume_linear", 0.0, fade)
			_fade_tw.tween_callback(p.stop).set_delay(fade)
	if nxt:
		nxt.stream = MUSIC[key]
		nxt.volume_linear = 0.0
		nxt.play()
		_fade_tw.tween_property(nxt, "volume_linear", 1.0, fade)


func sfx(key: String, volume_db := 0.0, pitch := 1.0) -> void:
	if key in muted_keys:
		return
	sound_played.emit(key)
	_play_stream(SFX[key], volume_db + GAIN_DB.get(key, 0.0), pitch)


func _play_stream(stream: AudioStream, volume_db: float, pitch: float) -> AudioStreamPlayer:
	var v := _free_voice()
	v.stream = stream
	v.volume_db = volume_db
	v.pitch_scale = pitch
	v.play()
	return v


## Play a layered SfxEvent (data/sfx/*.tres). opts:
##   intensity (0..1)  louder / heavier, adds layers with min_intensity
##   step (int)        note of the event's ladder (combo stack: card count - 1)
##   semitones         a fixed transpose on top (the Signature cutscene's rising chops)
##   volume_db         on top of the event's own level
func play_event(key: String, opts := {}) -> void:
	if key in muted_keys:
		return
	var ev: SfxEvent = EVENTS[key]
	var now := Time.get_ticks_msec()
	if ev.cooldown_ms > 0 and now - int(_event_ms.get(key, -100000)) < ev.cooldown_ms:
		return
	_event_ms[key] = now
	sound_played.emit(key)
	var intensity := clampf(float(opts.get("intensity", 0.0)), 0.0, 1.0)
	var shared := randf_range(-ev.pitch_semitones, ev.pitch_semitones)
	var musical := ev.ladder_semitones(int(opts.get("step", -1))) + ev.intensity_semitones * intensity 		+ float(opts.get("semitones", 0.0))
	var base_db := ev.volume_db + ev.intensity_db * intensity + float(opts.get("volume_db", 0.0))
	for layer in ev.layers:
		if layer.streams.is_empty() or intensity < layer.min_intensity or randf() >= layer.chance:
			continue
		var semis := shared + randf_range(-layer.pitch_semitones, layer.pitch_semitones)
		if layer.follow_pitch:
			semis += musical
		var db := base_db + layer.volume_db + randf_range(-layer.volume_jitter_db, layer.volume_jitter_db)
		var stream := _pick(layer)
		var wait := layer.delay + randf() * layer.delay_jitter
		if wait <= 0.0:
			_play_stream(stream, db, pow(2.0, semis / 12.0))
		else:
			# Real time: a hitstop (Engine.time_scale) must not stretch the layering.
			get_tree().create_timer(wait, true, false, true).timeout.connect(
				_play_stream.bind(stream, db, pow(2.0, semis / 12.0)))
	if ev.duck_db > 0.0 and ev.duck_time > 0.0:
		duck_music(ev.duck_db * maxf(intensity, 0.5), ev.duck_time)


## A take from the layer's pool, never the one it played last (when it has more than one).
func _pick(layer: SfxLayer) -> AudioStream:
	var n := layer.streams.size()
	if n == 1:
		return layer.streams[0]
	var last: int = _last_take.get(layer.get_instance_id(), -1)
	var i := randi() % n
	if i == last:
		i = (i + 1 + randi() % (n - 1)) % n
	_last_take[layer.get_instance_id()] = i
	return layer.streams[i]


## Dip the Music bus for `time` seconds so a hit lands on top of the soundtrack (sidechain feel):
## down fast, back up over the rest of the time.
func duck_music(db: float, time: float) -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	if bus < 0:
		return
	if _duck_tw and _duck_tw.is_valid():
		_duck_tw.kill()
	else:
		_music_bus_db = AudioServer.get_bus_volume_db(bus)
	var set_db := func(v: float) -> void: AudioServer.set_bus_volume_db(bus, v)
	_duck_tw = create_tween().set_ignore_time_scale()
	_duck_tw.tween_method(set_db, AudioServer.get_bus_volume_db(bus), _music_bus_db - db, 0.02)
	_duck_tw.tween_method(set_db, _music_bus_db - db, _music_bus_db, maxf(time - 0.02, 0.05)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## Muffle the music while a tip is up (Coach): 0 = normal, 1 = low-passed and quieter. Coach eases it.
## Its own effects on the Music bus, so it never fights duck_music or the player's volume.
func set_music_focus(t: float) -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	if bus < 0 or AudioServer.get_bus_effect_count(bus) < 2:
		return
	t = clampf(t, 0.0, 1.0)
	var lp := AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	var amp := AudioServer.get_bus_effect(bus, 1) as AudioEffectAmplify
	if lp == null or amp == null:
		return
	# Cutoff moves on a log scale, so the muffle sounds even all the way down.
	lp.cutoff_hz = exp(lerpf(log(20000.0), log(FOCUS_CUTOFF_HZ), t))
	amp.volume_db = -FOCUS_DB * t
	AudioServer.set_bus_effect_enabled(bus, 0, t > 0.0)
	AudioServer.set_bus_effect_enabled(bus, 1, t > 0.0)


## The player's volume for a bus ("Music", "SFX"), 0..1 on top of the level set in default_bus_layout.tres.
func set_volume(bus_name: String, v: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	if not _bus_db.has(bus_name):
		_bus_db[bus_name] = AudioServer.get_bus_volume_db(bus)
	if _duck_tw and _duck_tw.is_valid():
		_duck_tw.kill()
		_duck_tw = null
	AudioServer.set_bus_volume_db(bus, _bus_db[bus_name] + linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(bus, v <= 0.0)


func _free_voice() -> AudioStreamPlayer:
	for v in _voices:
		if not v.playing:
			return v
	# All busy: steal the one that has played longest.
	var best := _voices[0]
	for v in _voices:
		if v.get_playback_position() > best.get_playback_position():
			best = v
	return best


# ---------------------------------------------------------------- duel

## Call right after the Duel is created (turn 1 has already started).
func bind(d: Duel) -> void:
	_duel = d
	d.turn_started.connect(func(_turn: int) -> void: sfx("turn"))
	d.card_played.connect(_on_card_played)
	d.dish_revealed.connect(_on_dish)
	d.status_applied.connect(_on_status)
	d.cards_drawn.connect(_on_cards_drawn)
	d.confidence_lost.connect(_on_confidence_lost)
	d.flow_offer.connect(func(side: String, _choices: Array[ModifierDef]) -> void:
		if side == "player":
			sfx("flow_offer"))
	d.cuisine_reacted.connect(func(side: String, _recipe: RecipeDef, kind: String) -> void:
		if side == "player" and kind == "weak":
			sfx("weak_hit"))
	d.duel_ended.connect(_on_duel_ended)
	_on_cards_drawn("player", d.hand.size())  # Opening hand was dealt before we bound.
	if d.enemy_def.boss:
		sfx("boss")
		play_music("")  # Boss theme not made yet: no battle theme for the grand final.
	else:
		sfx("round_start")
		play_music("battle")


## Both chefs are heard: the rival chops and sizzles on its own turn too (a little quieter).
## Every card lands with a slap; an ingredient on the Counter also rings the next note of the
## Combo Stack ladder (1st card = do, 2nd = re, ...), and the knife chops a beat later.
func _on_card_played(side: String, card: CardInstance) -> void:
	var db := 0.0 if side == "player" else RIVAL_DB
	play_event("card_place", {volume_db = db})
	if card.def.special == "signature":
		sfx("signature", db)
	elif card.def.is_ingredient():
		var k: Kitchen = _duel.kitchen(side) if _duel else null
		if k and k.combo:
			play_event("stack_note", {step = k.stack(0).size() - 1, volume_db = db})
		play_event("chop", {volume_db = db})
	else:
		play_event("sizzle", {volume_db = db})


## A hand card lifts under the pointer: the same paper flick, softer. Throttled so sweeping
## across overlapping cards does not machine-gun.
func card_hover() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hover_ms < HOVER_GAP_MS:
		return
	_last_hover_ms = now
	sfx("card_draw", HOVER_DB, randf_range(1.0, 1.12))


## Only the player's own draws are heard; the rival's hand is not on screen.
func _on_cards_drawn(side: String, count: int) -> void:
	if side != "player":
		return
	for i in mini(count, DRAW_MAX):
		var pitch := randf_range(0.94, 1.08)
		if i == 0:
			sfx("card_draw", 0.0, pitch)
		else:
			get_tree().create_timer(DRAW_GAP * i).timeout.connect(sfx.bind("card_draw", 0.0, pitch))


## Confidence is the health bar: any real loss lands as a hit (fully blocked pressure is silent).
## Intensity grows with the share of max Confidence lost: HIT_FULL of it is a full-weight hit.
func _on_confidence_lost(target: String, amount: int, _source: String) -> void:
	var intensity := 0.3
	if _duel:
		intensity = float(amount) / maxf(1.0, _duel.fighter(target).max_confidence * HIT_FULL)
	play_event("hit", {intensity = intensity})


func _on_status(_target: String, status: String, _amount: int) -> void:
	sfx(STATUS_SFX.get(status, "debuff" if StatusDefs.is_debuff(status) else "buff"))


func _on_duel_ended(winner: String) -> void:
	if winner == "player":
		sfx("round_won")
		play_music("victory")
	else:
		play_music("game_over")


## Plate goes into the pot, then the bell rings with the dish reveal.
func _on_dish(_side: String, _recipe: RecipeDef, _perfect: bool, _signature: bool, _burnt: bool) -> void:
	sfx("pot")
	get_tree().create_timer(0.18).timeout.connect(sfx.bind("bell"))
