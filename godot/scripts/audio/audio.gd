extends Node
## Autoload "Audio": music + SFX. Listens to Duel signals (GDD §9: the logic never knows).
## Files live in res://audio/music and res://audio/sfx; names match the game state they play on.
##   Audio.play_music("battle")   Audio.sfx("bell")   Audio.bind(duel)

const MUSIC := {
	menu = preload("res://audio/music/Main_Menu.mp3"),
	deck = preload("res://audio/music/Building_Deck_Theme.mp3"),
	## Normal duels only. Boss / grand final gets its own theme later.
	battle = preload("res://audio/music/Battle_Theme.mp3"),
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
	sizzle = preload("res://audio/sfx/Pan sizzle.mp3"),
	chop = preload("res://audio/sfx/Prep Board chopping.mp3"),
	round_start = preload("res://audio/sfx/Round start.mp3"),
	round_won = preload("res://audio/sfx/Round won.mp3"),
	signature = preload("res://audio/sfx/Signature Dish activation.mp3"),
	timer = preload("res://audio/sfx/Timer running out warning.mp3"),
	turn = preload("res://audio/sfx/Turn change.mp3"),
	## Rendered with Lumina SFX (offline generator; CC0 source recordings, no credit required).
	ui_click = preload("res://audio/sfx/UI click.ogg"),
	card_draw = preload("res://audio/sfx/Card draw.ogg"),
	hit = preload("res://audio/sfx/Hit impact.ogg"),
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

## Volume balance per key, dB on top of the caller's volume. Measured as the RMS of the audible
## part of each file (ffmpeg silenceremove + astats) against its role:
## frequent small sounds sit near -29 dB, status / turn sounds near -27, big moments near -21.
## Change a number here to rebalance one sound without touching the file.
const GAIN_DB := {
	card_draw = -15.0,  # file is dense and loud (-13 dB RMS); five of them play per hand
	ui_click = -4.0,
	hit = -1.5,
	pot = 6.0,
	sizzle = 8.0,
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
const LOOPING: PackedStringArray = ["menu", "deck", "battle"]
## Enough for a rival turn (chops, pot, hits) plus a five-card draw without stealing voices.
const VOICES := 12
const FADE := 0.6
## Card draw: one flick per card, up to DRAW_MAX, spaced DRAW_GAP seconds apart.
const DRAW_MAX := 5
## Hovering a hand card (card_hover): softer than a draw, and at most one per HOVER_GAP_MS.
const HOVER_DB := -3.0
const HOVER_GAP_MS := 60
const DRAW_GAP := 0.07 # Same stagger as the hand's deal-in (duel_ui.gd); each flick is 0.15 s so they stay distinct.

## Two players so tracks crossfade.
var _music: Array[AudioStreamPlayer] = []
var _active := 0
var _music_key := ""
var _voices: Array[AudioStreamPlayer] = []
var _fade_tw: Tween
var _last_hover_ms := -1000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in LOOPING:
		MUSIC[k].loop = true
	for i in 2:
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


## Crossfade to a MUSIC key ("" = fade out). Same key again keeps playing.
func play_music(key: String) -> void:
	if key == _music_key:
		return
	_music_key = key
	var old := _music[_active]
	_active = 1 - _active
	var nxt := _music[_active]
	if _fade_tw and _fade_tw.is_valid():
		_fade_tw.kill()
	_fade_tw = create_tween().set_parallel()
	if old.playing:
		_fade_tw.tween_property(old, "volume_db", -60.0, FADE)
		_fade_tw.chain().tween_callback(old.stop)
	if key != "":
		nxt.stream = MUSIC[key]
		nxt.volume_db = -60.0
		nxt.play()
		_fade_tw.tween_property(nxt, "volume_db", 0.0, FADE)


func sfx(key: String, volume_db := 0.0, pitch := 1.0) -> void:
	var v := _free_voice()
	v.stream = SFX[key]
	v.volume_db = volume_db + GAIN_DB.get(key, 0.0)
	v.pitch_scale = pitch
	v.play()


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
		play_music("")  # Boss theme not made yet: no Battle_Theme for the grand final.
	else:
		sfx("round_start")
		play_music("battle")


## Both chefs are heard: the rival chops and sizzles on its own turn too.
func _on_card_played(_side: String, card: CardInstance) -> void:
	if card.def.special == "signature":
		sfx("signature")
	elif card.def.is_ingredient():
		sfx("chop")
	else:
		sfx("sizzle")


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
func _on_confidence_lost(_target: String, _amount: int, _source: String) -> void:
	sfx("hit")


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
