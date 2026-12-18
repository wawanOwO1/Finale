class_name DuelUI
extends CanvasLayer
## Duel HUD (GDD §7.2), the Godot port of the old ui/hud.ts + ui/drag.ts.
## Placement of every block lives in duel_ui.tscn (move them in the 2D editor); this script
## fills them from the Duel state on `changed`, runs the card drag, tooltips and feedback.
##
## Cards are DRAGGED: ingredients onto a Station (solitaire stack), techniques up out of the hand.
## The top card of a station can be dragged onto another station (once per turn).
## Shortcuts: E = End Turn, S = Serve the best station.

signal restart_requested
## The pointer just moved onto a different card of the hand (the card lifts).
signal card_hovered

const CARD_VIEW := preload("res://scenes/ui/card_view.tscn")
const MODIFIER_BADGE := preload("res://scenes/ui/modifier_badge.tscn")
const FLOW_PICK_CARD := preload("res://scenes/ui/flow_pick_card.tscn")
const DRAG_THRESHOLD := 6.0
## Techniques play when released above this fraction of the screen height.
const PLAY_ZONE_FRAC := 0.66
const CUTIN_SHADER := """
shader_type canvas_item;
// Canvas cut-in rays (duel_moments.html 3), on the 640x360 grid: 28 wedges round (320, 180), every
// other one tints the dimmed table gold #a06e2b by 0.55 - 0.35 t (t = distance / 220). Pixel-stepped.
uniform float spin = 0.0;
uniform float aspect = 1.7778;
void fragment() {
	vec2 g = floor(UV * vec2(640.0, 360.0)) - vec2(320.0, 180.0);
	float a = atan(g.y, g.x / 1.4) + 0.12 + radians(spin);
	float seg = floor((a + 3.14159265) / (3.14159265 / 14.0));
	float t = min(1.0, length(vec2(g.x / 1.6, g.y)) / 220.0);
	float on = 1.0 - mod(seg, 2.0);
	COLOR = vec4(0.627, 0.431, 0.169, on * (0.55 - 0.35 * t));
}
"""

var duel: Duel
## Paces the turn loop and the rival's steps (GRAND_DESIGN §1). The TurnDirector node in main.tscn;
## main.gd hands it over.
var director: TurnDirector
## Set by main.gd: the discoveries the Almanac window shows (GRAND_DESIGN §6).
var almanac_keeper: AlmanacKeeper
## Tab was pressed on the rival turn: open the Almanac as soon as it is the player's turn.
var _almanac_queued := false
## Screen positions of the 3D anchors, pushed every frame by main.gd.
var anchors := {rival = Vector2(1400, 300), player = Vector2(600, 400), board = Vector2(300, 400),
		rival_stations = Vector2(1300, 420)}

@export_group("Hand")
## Card size in hand (1 = the card_view.tscn size). Hover grows it a little more.
@export_range(0.5, 3.0, 0.05) var hand_card_scale := 1.9
## How much neighbouring cards overlap, as a share of the card width.
@export_range(-0.2, 0.6, 0.01) var hand_overlap := -0.065
## The whole hand may be at most this share of the screen width.
@export_range(0.3, 1.0, 0.01) var hand_max_width := 0.6
## How far the cards sink below the bottom edge (em, before scaling).
@export var hand_sink_em := 0.8
## Moves the hand right of center (em) so it clears the player panel and draw pile.
@export var hand_offset_em := 1.0
## Fan: degrees per card away from the middle, and the arc drop (em per card²). The canvas hand
## (duel_hud.html) is a flat row: both 0.
@export var hand_fan_deg := 0.0
@export var hand_arc_em := 0.0
@export_group("Intro")
## The opening hand waits face down through 3 · 2 · 1 and flips after FIGHT!: seconds per card,
## and the delay between neighbouring cards.
@export var intro_flip_time := 0.32
@export var intro_flip_stagger := 0.07
@export_group("The Pass skin")
## Sprites swapped at run time (the placed ones live in duel_ui.tscn, see art/the_pass/layout.json).
@export var bell_idle: Texture2D = preload("res://assets/ui/pass/ui/bell_idle.png")
@export var bell_ready: Texture2D = preload("res://assets/ui/pass/ui/bell_ready.png")
@export var heat_pip_on: Texture2D = preload("res://assets/ui/pass/ui/heat_pip_on.png")
@export var heat_pip_off: Texture2D = preload("res://assets/ui/pass/ui/heat_pip_off.png")
@export var hype_star_off: Texture2D = preload("res://assets/ui/pass/ui/hype_star_off.png")
@export var hype_star_on: Texture2D = preload("res://assets/ui/pass/ui/hype_star_on.png")
@export var stamp_perfect: Texture2D = preload("res://assets/ui/pass/ui/stamp_perfect.png")
@export var stamp_cooked: Texture2D = preload("res://assets/ui/pass/ui/stamp_cooked.png")
## Rival face-down cards fanned across a tray: card size and step (px).
@export var rival_back_size := Vector2(62, 86)
@export var rival_back_step := 30.0
## Recipe step icons on the Order Ticket paper (em).
@export var ticket_icon_em := 1.5
## Cuisine emblems on the rival's HOME / WEAK / KNOWS badges (px; a multiple of the 32 px art stays crisp).
@export var cuisine_emblem_px := 42
@export_group("Layout D Counter")
## Counter card size (px) and its top edge inside %Counter (brackets sit above it).
@export var counter_card_size := Vector2(120, 164)
@export var counter_card_top := 52.0
## Distance between cards while the row fits; they overlap once it would not.
@export var counter_step := 128.0
@export_group("Serve count-up")
## Balatro-style tally before a Counter Serve lands. Holding the mouse or Space plays it faster.
@export var serve_countup := true
@export_range(0.05, 1.0, 0.01) var countup_card_time := 0.16
@export_range(0.05, 1.0, 0.01) var countup_dish_time := 0.27
@export_range(0.05, 1.0, 0.01) var countup_link_time := 0.17
@export_range(0.1, 1.5, 0.01) var countup_slam_time := 0.4
## How far a counted card springs up, and how far it stays raised (px).
@export var countup_lift := 40.0
@export var countup_rest := 24.0
@export_range(1.0, 6.0, 0.5) var countup_hold_speed := 3.0
## Every tally step rings the next note of data/sfx/stack_note.tres (do, re, mi, …), so a longer combo
## climbs higher. Highest note (7 = one octave up), and the level on top of the event's own.
@export_range(7, 21) var countup_top_note := 16
@export_range(-12.0, 12.0, 0.5) var countup_note_db := 5.0
@export_group("Serve attack")
## Dish note: top edge of its box for a rival Serve, and for Apis's Counter Serve.
@export var banner_y := 528.0
@export var banner_combo_y := 162.0
@export_range(0.1, 1.5, 0.01) var attack_charge_time := 0.55
## Seconds between two cards' bolts; a big Counter fires faster to stay under attack_max_time.
@export_range(0.05, 0.5, 0.01) var attack_gap := 0.16
@export_range(0.3, 3.0, 0.05) var attack_max_time := 1.3
## Energy ball, from the middle of the score slot.
@export var attack_ball_offset := Vector2(0, -150)
@export_range(0.0, 0.5, 0.01) var attack_shake := 0.14
## First damage number, from the corner of the rival's tray, and the step to the next column / row.
@export var hit_number_at := Vector2(30, 14)
@export var hit_number_step := Vector2(135, 46)
@export_group("Drag + drop")
## Held card: extra size on top of the hand scale while its arrow is out.
@export_range(1.0, 1.6, 0.01) var hold_scale := 1.12
## Number the hand cards in the order that cooks the most dishes this turn (Duel.combo_plan).
@export var recipe_hints := true
## Set by Main: the number hints only teach the first duel of a run; after that the player reads the
## Menu Board and finds the combos.
var teach_order := true
## Set by Main: the VS intro plays before the countdown (Head Chefs only, Season.has_vs_intro).
var show_vs := true
## Other hand cards dim to this while a card is held.
@export var hold_dim := Color(0.45, 0.45, 0.5)
## Seconds the card flies onto a station / toward its target on release.
@export_range(0.05, 0.5, 0.01) var drop_time := 0.13
## Landed card squash (x grows, y shrinks), then it springs back.
@export var land_squash := Vector2(1.18, 0.82)
@export_range(0.05, 0.6, 0.01) var land_spring_time := 0.28
## A drop that finishes a dish bursts this much bigger (DropFx strength).
@export_range(1.0, 3.0, 0.1) var dish_ready_burst := 2.2
@export_group("FX")
## Pressure loss that slams a big number instead of the usual float (FX_MASTERPLAN.md §5.6).
@export var slam_number_at := 15
@export_group("Warnings")
## On Fire: %EdgeWarning pulses red and this alarm plays once as the Counter catches fire.
@export var fire_alarm_sfx := "timer"
@export var fire_alarm_db := -2.0
## Last Heat: its flame blinks while Heat is 1, and a high bell dings once as Heat drops to 1.
@export var last_heat_sfx := "bell"
@export var last_heat_pitch := 1.6
@export var last_heat_db := -4.0
## Seconds per blink of the last flame.
@export var last_heat_blink := 0.7
@export_group("")

## Focus Mode (set by Main): no rival trays, and floating numbers sit on the HUD portraits
## instead of the (hidden) 3D chefs.
var focus_mode := false
var _views: Array[CardView] = []
var _prev_hand := {}
## Warnings: On Fire last refresh, Heat last refresh, and the last flame's blink loop.
var _was_fire := false
var _prev_heat := -1
var _heat_blink: Tween
var _placed_uid := -1
var _hover: CardView
var _drag := {}
var _busy := false
## The hand shows card backs (intro countdown); new CardViews start face down too.
var _hand_face_down := false
## Round shown by the announcer ("ROUND 2"). Set by main.gd before bind().
var round_number := 1
## Part of a run (Course Path): the result button says Continue / New run instead of Duel again.
var run_mode := false
## In a run: a loss ends it ("New run"). Off for calendar free-day duels (GDD §5.3): "Continue".
var loss_ends_run := true
## Set by main.gd: the result announcer waits for its finish cutscene.
var fx: FxDirector
## One frame per station (PanelContainer); meta "holder" = the stack Control.
var _cols: Array[PanelContainer] = []
## Dragging a station's top card to another station.
var _sdrag := {}
var _announcer: Announcer
var _emote_holder: Control
var _emote: EmoteBubble
var _result_done := false
## The YOU WINS! / LOSER frame is playing (before the result box).
var _result_playing := false
## Recipe Book page shown (index into _book_recipes).
var _book_recipes: Array[RecipeDef] = []
var _book_page := 0
var _smug_armed := true
var _angry_shown := false
var _hype_pulse: Tween
var _serve_pulse: Tween
var _toast_tw: Tween
var _banner_tw: Tween
var _cutin_tw: Tween
var _tip_owner: Control
## Last mouse position in HUD coordinates (from events, so it also works with pushed input).
var _mouse := Vector2(-1000, -1000)


func _ready() -> void:
	(%MenuBoard as MenuBoard).pointed.connect(_on_ticket_pointed)
	(%ServeFx as ServeFx).bolt_landed.connect(_on_bolt_landed)
	%EndTurn.pressed.connect(_end_turn)
	%RestartButton.pressed.connect(func() -> void:
		# The result box closes; in a run the Course Path comes next (LEVEL_DESIGN.md §2).
		_result_done = false
		%Overlay.hide()
		restart_requested.emit())
	%AlmanacButton.pressed.connect(toggle_almanac)
	%BookAlmanac.pressed.connect(toggle_almanac)
	%Almanac.closed.connect(_refresh_almanac_dot)
	%Bell1.pressed.connect(_serve.bind(0))
	%Bell2.pressed.connect(_serve.bind(1))
	%CounterBell.pressed.connect(_serve.bind(0))
	%CounterClear.pressed.connect(func() -> void: if not _locked(): _report(duel.clear_station(0)))
	_build_static()
	for n in [%Cookbook, %Overlay, %Toast, %DishBanner, %CutIn, %Tooltip, %FlowPick]:
		n.hide()
	# Rival emote follows the head; announcer covers everything but the tooltip.
	_emote_holder = Control.new()
	_emote_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%Root.add_child(_emote_holder)
	%Root.move_child(_emote_holder, %Floaters.get_index())
	_emote = EmoteBubble.new()
	_emote_holder.add_child(_emote)
	_announcer = Announcer.new()
	%Root.add_child(_announcer)
	%Root.move_child(_announcer, %Tooltip.get_index())


# ================================================================ public API

## Pre-duel Recipe Book (Recipe Book v2 board): one recipe per spread, dish on the left page,
## cooking order on the right, chapter ribbons per book. During the duel the Order Tickets hint.
## Await it: `await ui.show_cookbook(recipes)`.
func show_cookbook(recipes: Array[RecipeDef]) -> void:
	%Overlay.hide()
	_book_recipes = recipes
	_build_ribbons()
	_show_book_page(0)
	%Cookbook.show()
	_pop_in(%Cookbook)
	_refresh_almanac_dot()
	await %StartButton.pressed
	%Cookbook.hide()
func bind(d: Duel) -> void:
	duel = d
	_prev_hand = {}
	_was_fire = false
	_prev_heat = -1
	%EdgeWarning.active = false
	_result_done = false
	_smug_armed = true
	_angry_shown = false
	_sdrag = {}
	_emote.clear()
	d.confidence_lost.connect(_emote_on_hit)
	d.signature_served.connect(func(side: String, _dish: String) -> void: if side == "player": _emote.pop("shocked"))
	d.turn_started.connect(func(_turn: int) -> void: _emote_on_intent())
	d.duel_ended.connect(_on_duel_ended)
	%VenueSub.text = "vs %s" % d.enemy_def.name
	d.changed.connect(_refresh)
	d.dish_revealed.connect(_show_dish)
	d.mise_en_place.connect(func(side: String, _drawn: CardInstance, _given: CardInstance) -> void: show_mise(side))
	d.cuisine_reacted.connect(_on_cuisine_reacted)
	d.weakness_shifted.connect(func(reason: String, cuisine: String) -> void:
		# Phase 2 has its own callout (_on_gimmick) that names the new weakness.
		if reason == "studied":
			_toast("%s studied your trick!" % d.enemy_def.name)
		elif not d.has_phase2():
			_toast("%s changes tactics: now weak to %s!" % [d.enemy_def.name, RecipeDef.cuisine_name(cuisine)]))
	d.gimmick.connect(_on_gimmick)
	d.flow_offer.connect(_on_flow_offer)
	d.modifier_gained.connect(_on_modifier_gained)
	d.combo_scored.connect(_on_combo_scored)
	d.counter_on_fire.connect(func(_side: String) -> void: _toast("The Counter is ON FIRE! Serve or Clear it."))
	d.counter_burned.connect(func(_side: String, cards: int, penalty: int) -> void:
		_toast("The Counter burns! %d cards lost, -%d Confidence." % [cards, penalty]))
	d.intent_telegraphed.connect(func(kind: String) -> void: _bump(%RivalIntentBubble, 1.2))
	d.disruption.connect(_on_disruption)
	%FlowPick.hide()
	d.confidence_lost.connect(func(target: String, amount: int, source: String) -> void:
		if source == "pressure" and amount >= slam_number_at:
			_slam_number(_anchor(target), "-%d" % amount, amount)
		else:
			_float(_anchor(target), "-%d" % amount, Pal.ORANGE if source == "spicy" else Pal.RED, 2.3))
	d.pressure_dealt.connect(func(target: String, _amount: int, blocked: int) -> void:
		if blocked > 0:
			_float(_anchor(target), str(blocked), Pal.BLUE, 1.4, "composure"))
	d.composure_gained.connect(func(target: String, amount: int) -> void:
		_float(_anchor(target), "+%d" % amount, Pal.BLUE, 1.4, "composure", 0.12))
	d.status_applied.connect(func(target: String, status: String, amount: int) -> void:
		var bad := StatusDefs.is_debuff(status)
		_float(_anchor(target), "%s %d" % [StatusDefs.display_name(status), amount],
				Color("#b46ad6") if bad else Color("#7ac36a"), 1.1, status, 0.24))
	_strike = {}
	_counted = false
	(%ServeFx as ServeFx).clear()
	%Hand.modulate = Color.WHITE
	%MenuBoard.modulate = Color.WHITE
	%CounterMarks.modulate = Color.WHITE
	_refresh()
	for side in ["player", "enemy"]:
		hp_bar(side).snap()
	_intro()


## 3 · 2 · 1 · ROUND N · FIGHT! Input is blocked until it ends.
func _intro() -> void:
	_busy = true
	_hide_tip()
	# The opening hand sits face down until FIGHT!, then flips over.
	_hand_face_down = true
	for v in _views:
		v.set_face_down(true)
	var d := duel
	# Head Chefs get their VS screen first (FX_MASTERPLAN.md §6.4), then 3 · 2 · 1.
	if show_vs:
		await vs_intro().play(duel.enemy_def)
	await _announcer.intro(round_number)
	if d != duel:
		return
	await _flip_hand_up()
	await director.first_turn()
	_busy = false
	_emote_on_intent()


## End Turn (button or E): the Turn Director plays the rival's turn and hands it back.
func _end_turn() -> void:
	if _locked():
		return
	var r := duel.end_turn()
	if not r.ok:
		_reject(r.reason)
		return
	_hide_tip()
	director.rival_turn()


func announcer() -> Announcer:
	return _announcer


## "Hold click or Space to speed up" (SpeedHint in duel_ui.tscn), shown on the rival turn.
func speed_hint() -> Label:
	return %SpeedHint


## Full-screen flash / desaturate overlay, driven by FxDirector.
func fx_screen() -> ColorRect:
	return %FxScreen


## F3 overlay (FPS, draw calls, particles, FX state).
func fx_debug() -> FxDebug:
	return %FxDebug


## The Course Path screen (LEVEL_DESIGN.md §2).
func course_path() -> CoursePathView:
	return %CoursePath


## VS screen before the countdown.
func vs_intro() -> VsIntro:
	return %VsIntro


## Layer above the HUD holding the cut-in, letterbox and every FX overlay: a cutscene can fade the
## HUD (%Root) out and keep these.
func fx_layer() -> CanvasLayer:
	return %FxLayer


## The HUD root (a cutscene fades its modulate).
func hud_root() -> Control:
	return %Root


func letterbox() -> Control:
	return %Letterbox


## Procedural speed lines / shockwave ring, driven by FxDirector.
func fx_lines() -> ColorRect:
	return %FxLines


## Particles + manga words, driven by FxDirector.
func fx_hud() -> FxHud:
	return %FxHud


## Confidence bar of a side ("player" | "enemy").
func hp_bar(target: String) -> HpBar:
	return %RivalHp if target == "enemy" else %PlayerHp


## The Serve bell of a station (0 or 1).
func serve_button(station: int) -> BaseButton:
	if duel and duel.combo():
		return %CounterBell
	return %Bell1 if station == 0 else %Bell2


## Where a side's last Serve happened: Apis's served station, or the rival's face-down stations.
func serve_rect(side: String) -> Rect2:
	if side == "enemy":
		return target_rect("enemy") if focus_mode else %RivalKitchen.get_global_rect()
	# The per-card attack lands on the rival, so its final hit plays there too.
	if not _strike.is_empty():
		return %RivalPortrait.get_global_rect()
	var si := duel.last_served_station if duel else -1
	if si >= 0 and si < _cols.size() and is_instance_valid(_cols[si]):
		return _cols[si].get_global_rect()
	return %Board.get_global_rect()


## Where a just-played card landed: the top edge of the top card of its station (crumbs spill
## over the ticket and the dark panel, not over the card's own color), or the rival's stations.
func card_point(side: String, card: CardInstance) -> Vector2:
	if side == "enemy" or duel == null:
		return serve_rect("enemy").get_center()
	for i in duel.stations.size():
		if card in duel.stations[i]:
			var r := _top_card_rect(i)
			if r.has_area():
				return Vector2(r.get_center().x, r.position.y)
	return %Board.get_global_rect().get_center()


## A side's floating-number spot (above the chef).
func hit_point(target: String) -> Vector2:
	return _anchor(target)


## Locks card/station input (rival turn, banners). The result sequence also sets it.
func set_busy(on: bool) -> void:
	_busy = on
	if on:
		_hide_tip()


## E3: the rival "thinks" for a moment before each step.
func rival_think(seconds: float) -> void:
	_emote.pop("think")
	await get_tree().create_timer(seconds).timeout


## A rival step was applied (GRAND_DESIGN §1.3). Numbers, statuses and the dish reveal float up
## from the duel's own signals; this adds what the step itself looks like, never the card face.
func rival_act(action: Dictionary) -> void:
	if _emote.kind == "think":
		_emote.clear()
	match action.get("kind", ""):
		"place":
			# The new face-down card drops onto its station.
			var back: Control = _rival_tops.get(action.station)
			if back:
				back.pivot_offset = back.size / 2.0
				back.position.y -= Pal.em(1.2)
				back.scale = Vector2.ONE * 1.3
				var tw := create_tween().set_parallel()
				tw.tween_property(back, "position:y", back.position.y + Pal.em(1.2), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(back, "scale", Vector2.ONE, 0.22)
		"technique":
			_float(_anchor("enemy") + Vector2(0, -Pal.em(1.5)), "Technique!", Pal.CREAM, 1.0, "technique")
		"serve":
			pass
		_:
			# Old intent-pattern rival: its intent badge pulses.
			var intent: Control = %Intent
			intent.pivot_offset = intent.size / 2.0
			var tw := create_tween()
			tw.tween_property(intent, "scale", Vector2.ONE * 1.25, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(intent, "scale", Vector2.ONE, 0.15)


func _on_duel_ended(winner: String) -> void:
	var won := winner == "player"
	if won:
		_emote.pop("sad")
	else:
		_emote.clear()
		_emote.pop("smug")
	_busy = true
	_hide_tip()
	await get_tree().create_timer(0.7).timeout
	# The finish cutscene (FX_MASTERPLAN.md §6.3) plays first; the announcer follows it.
	while fx and fx.finish_pending() and duel and duel.over():
		await get_tree().process_frame
	await _play_result(won)
	_busy = false
	_result_done = true
	_refresh()


## Rival emotes (ART_DIRECTION §5): smug when Apis is low, shocked by a big hit, angry when beaten down.
func _emote_on_hit(target: String, amount: int, _source: String) -> void:
	if duel == null or duel.over():
		return
	if target == "player":
		var low := duel.player.confidence <= duel.player.max_confidence * 0.3
		if low and _smug_armed:
			_smug_armed = false
			_emote.pop("smug")
		return
	if amount >= 15:
		_emote.pop("shocked")
	if not _angry_shown and duel.enemy.confidence <= duel.enemy.max_confidence * 0.25:
		_angry_shown = true
		var wait := 1.7 if _emote.visible else 0.05
		get_tree().create_timer(wait).timeout.connect(func() -> void:
			if duel and not duel.over():
				_emote.pop("angry", true))


## On Apis's turn the rival shows a mood instead of an intent (GRAND_DESIGN §3.4): vague on
## purpose. A drafting rival: Confident = a big dish is ready on its counter, Wary = it is low.
func _emote_on_intent() -> void:
	if duel == null or duel.phase != "player" or _announcer.visible:
		return
	if duel.drafting():
		var m := RivalAI.mood(duel)
		if m != "":
			_emote.pop(m)
		return
	var it := duel.intent()
	if it and it.has_attack() and duel.pressure_from("enemy", it.attack) >= 10:
		_emote.pop("confident")


# ================================================================ static build

func _build_static() -> void:
	# Top bar
	_tip(%HypeBar, "Hype", Keywords.BASE.Hype.text, "hype")
	_tip(%AlmanacButton, "Almanac", "Everything you have discovered: ingredients, techniques, recipes and rivals. Pauses the duel. Shortcut: Tab.", "book")
	_tip(%PlayerHp, "Confidence", Keywords.BASE.Confidence.text + "\nBlue cap: Composure.", "confidence")
	_tip(%RivalHp, "Confidence", Keywords.BASE.Confidence.text + "\nBlue cap: Composure.", "confidence")
	_tip(%HeatFlame, "Heat", Keywords.BASE.Heat.text, "heat")
	_tip(%IconShield, "Composure", Keywords.BASE.Composure.text, "composure")
	_tip(%PlayerPortraitFrame, "Apis", "You. Confidence at 0 = you give up.", "confidence")
	_tip(%DrawPile, "Draw pile", "Cards you will draw. Shuffled from the discard pile when empty.", "draw")
	_tip(%DiscardPile, "Discard pile", "Played and discarded cards. Shuffled back when the draw pile runs out.", "discard")
	%RivalDrawPile.add_theme_stylebox_override("panel", Ui.pad(HudKit.box(Pal.RED_DARK, Pal.HUD_INK, 0.2, 0.3), 0.5, 0.25))
	_tip(%RivalDrawPile, "Rival draw pile", "Cards the rival has left to draw.", "draw")
	# The rival's name and title live in the portrait tooltip (fewer words on screen).
	%RivalName.hide()
	%RivalTitle.hide()
	_tip(%RivalHand, "Rival hand", "Cards in the rival's hand (face down).", "draw")
	_tip(%RivalHeat, "Rival Heat", "Heat the rival has left this turn.", "heat")
	# Buttons: END and the Almanac use their sprites (styleboxes in duel_ui.tscn).
	%EndTurn.text = ""
	_tip(%EndTurn, "End Turn", "Discard your hand and hand the kitchen to the rival. Shortcut: E.", "discard")
	%PrevPage.pressed.connect(func() -> void: _show_book_page(_book_page - 1))
	%NextPage.pressed.connect(func() -> void: _show_book_page(_book_page + 1))
	# Cut-in background
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = CUTIN_SHADER
	mat.shader = sh
	%CutInRays.material = mat
	# Combo Stack HUD (GDD §4.3–4.9): the nodes live in duel_ui.tscn, the pixel skin is set here.
	# (ComboScore, the slabs and the pass use the layout D styleboxes in duel_ui.tscn.)
	%RivalIntentBubble.add_theme_stylebox_override("panel", Ui.pad(HudKit.box(Pal.PAPER, Pal.RED, 0.2, 0.4), 0.5, 0.3))
	Ui.style_button(%CounterClear, Pal.HUD_EMPTY, Pal.HUD_MUTED, 0.75, 0.4, 0.2)
	_square_button(%CounterClear, Pal.HUD_EMPTY)

## Square pixel look on top of Ui.style_button (keeps its colors and font).
func _square_button(b: Button, bg: Color) -> void:
	var px := Pal.em(0.6)
	var normal := Ui.pad(HudKit.box(bg), px / Pal.EM, 0.3)
	var hover := Ui.pad(HudKit.box(bg.lightened(0.08)), px / Pal.EM, 0.3)
	var pressed := Ui.pad(HudKit.box(bg.darkened(0.05), Pal.INK, 0.18, 0.08), px / Pal.EM, 0.3)
	var disabled := Ui.pad(HudKit.box(Color(bg, 0.45), Color(Pal.INK, 0.45), 0.18, 0.25), px / Pal.EM, 0.3)
	disabled.shadow_color = Color(Pal.INK, 0.45)
	for pair in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled], ["hover_pressed", pressed]]:
		b.add_theme_stylebox_override(pair[0], pair[1])



# ================================================================ render

func _refresh() -> void:
	if duel == null:
		return
	_refresh_almanac_dot()
	var d := duel
	# live = the player can act. During the rival turn the intent stays up (it is being played).
	var live := d.phase == "player"

	# Rival panel (top-right)
	# Old pattern rivals show their intent; a drafting rival shows face-down stations instead.
	%Intent.visible = not d.over() and not d.drafting()
	if %Intent.visible:
		_fill_intent(d.intent())
	# Layout D: the rival's short dishes always sit in their tray (Focus Mode too).
	%RivalKitchen.visible = d.drafting() and (d.combo() or not focus_mode)
	%RivalInfo.visible = d.drafting()
	# Focus Mode keeps the rival info row for its Flow and gimmick (Bruno flare), not its hand/Heat.
	for n: Control in [%RivalHandIcon, %RivalHand, %RivalHeatIcon, %RivalHeat]:
		n.visible = not focus_mode
	%RivalDrawPile.visible = false
	if d.drafting():
		_refresh_rival_kitchen()
	%RivalName.text = d.enemy_def.name
	%RivalTitle.text = d.enemy_def.title
	# Layout D name plates and the pass labels.
	%RivalPlateName.text = d.enemy_def.name.to_upper()
	%RivalPlateTitle.text = _fit_title(%RivalPlateTitle, d.enemy_def.title)
	%PassRivalLabel.text = d.enemy_def.name
	%RivalLetter.text = d.enemy_def.name.left(1).to_upper()
	_tip(%RivalPortrait, d.enemy_def.name, d.enemy_def.title, "confidence")
	_fill_rival_cuisine()
	%RivalHp.ratio = float(d.enemy.confidence) / d.enemy.max_confidence
	%RivalHp.shield = d.enemy.composure
	%RivalHp.text = "%d/%d" % [d.enemy.confidence, d.enemy.max_confidence]
	%RoundLabel.text = "ROUND %d" % round_number
	_fill_statuses(%EnemyStatuses, d.enemy)
	%EnemyFlow.visible = d.drafting()
	_fill_flow(%EnemyFlow, "enemy")

	# Player
	%PlayerHp.ratio = float(d.player.confidence) / d.player.max_confidence
	%PlayerHp.shield = d.player.composure
	%PlayerHp.text = "%d/%d" % [d.player.confidence, d.player.max_confidence]
	var pips := %HeatRow.get_children().filter(func(n: Node) -> bool: return n is TextureRect)
	for i in pips.size():
		var pip := heat_pip_on if i < d.player.heat else heat_pip_off
		# Spent or gained Heat pops its pip.
		if pips[i].texture != pip:
			pips[i].texture = pip
			_bump(pips[i], 1.5)
	%HeatText.text = str(d.player.heat)
	_warn_last_heat(d, pips)
	%IconShield.modulate.a = 1.0 if d.player.composure > 0 else 0.35
	if %ShieldValue.text != str(d.player.composure) and d.player.composure > 0:
		_bump(%IconShield, 1.3)
	%ShieldValue.text = str(d.player.composure)
	%ShieldValue.visible = d.player.composure > 0
	_fill_statuses(%PlayerStatuses, d.player)
	_fill_flow(%PlayerFlow, "player")
	%DrawCount.text = str(d.draw_pile.size())
	%DiscardCount.text = str(d.discard.size())

	# Hype
	var full := d.hype >= Duel.MAX_HYPE or d.signature_armed
	%HypeBar.max_value = Duel.MAX_HYPE
	var more: bool = d.hype > %HypeBar.value
	if (%HypeBar as SegBar).slide_to(d.hype) and more:
		_bump(%HypeStar, 1.35)
	%HypeBar.full = full
	%HypeStar.texture = hype_star_on if full else hype_star_off
	_hype_pulse = _pulse(%HypeBar, full, _hype_pulse)

	# Hand
	_rebuild_hand(live)

	# Stations: solitaire stacks with an Order Ticket each (ART_DIRECTION §6), or the one Counter.
	_refresh_stations()
	_refresh_combo_hud()
	_refresh_menu_board()
	_refresh_hints(live)
	_placed_uid = -1
	%EndTurn.disabled = not live
	if d.player.confidence > d.player.max_confidence * 0.3:
		_smug_armed = true

	# End of duel (after the FINISHED announcer)
	%Overlay.visible = d.over() and (_result_done or _result_playing)
	%EndBox.visible = _result_done
	if d.over() and _result_done:
		_fill_result_box(d)
		_pop_in(%EndBox)


## The result box (duel_moments.html 5 Victory / 6 Defeat): title, a rule, three lines, a gold button.
## "Prep Cook · Trickster · Handheld" without the parts at the end that the plate has no room for (the
## tooltip has the whole title).
func _fit_title(l: Label, title: String) -> String:
	var parts := title.split(" · ")
	while parts.size() > 1 and l.get_theme_font("font").get_string_size(" · ".join(parts), HORIZONTAL_ALIGNMENT_LEFT, -1,
			l.get_theme_font_size("font_size")).x > l.size.x:
		parts.remove_at(parts.size() - 1)
	return " · ".join(parts)


func _fill_result_box(d: Duel) -> void:
	var won := d.phase == "won"
	%ResultTitle.text = "VICTORY" if won else "DEFEAT"
	%ResultTitle.base = Color("#76352f") if won else Color("#6e5848")
	var lines: PackedStringArray = []
	if won:
		lines = ["%s gives up in %d turns." % [d.enemy_def.name, d.turn], "Confidence left: %d" % d.player.confidence]
		var extra: PackedStringArray = []
		if run_mode and d.enemy_def.tips > 0:
			extra.append("+%d Tips" % d.enemy_def.tips)
		if run_mode and d.win_heal() > 0:
			extra.append("Second Wind: +%d Confidence" % d.win_heal())
		lines.append("  ·  ".join(extra))
	else:
		lines = ["%s out-cooked you this time." % d.enemy_def.name,
				"The run ends here." if run_mode and loss_ends_run else "Confidence left: 0", ""]
	%ResultText.text = lines[0]
	%ResultLine2.text = lines[1]
	%ResultLine3.text = lines[2]
	%RestartButton.text = ("Continue" if won or not loss_ends_run else "New run") if run_mode else "Duel again"
	%RestartLabel.text = %RestartButton.text.to_upper()
	# cbig centres on the button: x + w / 2 - floor(width / 2).
	%RestartLabel.position.x = (60 - floorf(PixelText.text_w(%RestartLabel.text) * 2 / 2.0)) * 3.0


## The end of the duel plays in the Overlay: Victory = radial dim, VictoryFx (turning gold light, confetti
## drifting down like snow, for as long as the Overlay is up) and YOU WINS! slammed in;
## Defeat = the table drains to grey and LOSER falls letter by letter. Then the result box.
func _play_result(won: bool) -> void:
	var d := duel
	_result_playing = true
	%EndBox.hide()
	%Overlay.show()
	%Desat.visible = not won
	%DimVictory.visible = won
	%VictoryFx.visible = won
	%WinWord.visible = won
	%LoseWord.visible = not won
	%FinishText.text = "FINISHED · TURN %d" % d.turn
	%FinishText.add_theme_color_override("font_color", Color("#c3a284") if won else Color("#a8896f"))
	var pw := PixelText.text_w(%FinishText.text) + 16
	%FinishPill.position = Vector2(roundf(320 - pw / 2.0), 115 if won else 119) * 3.0
	%FinishPill.size = Vector2(pw, 13) * 3.0
	%FinishPill.modulate.a = 0.0
	var tw := create_tween()
	for n: CanvasItem in [%Desat, %DimVictory, %VictoryFx]:
		n.modulate.a = 0.0
		tw.parallel().tween_property(n, "modulate:a", 1.0, 0.3)
	if won:
		var ww: float = PixelText.text_w(%WinWord.text) * 7
		%WinWord.position.x = (320 - floorf(ww / 2.0)) * 3.0
		%WinWord.pivot_offset = %WinWord.size / 2.0
		%WinWord.scale = Vector2(1.6, 0.5)
		tw.tween_property(%WinWord, "scale", Vector2(0.92, 1.12), 0.12).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(%WinWord, "scale", Vector2.ONE, 0.1)
		_sfx("bell")
	else:
		for c in %LoseWord.get_children():
			c.queue_free()
		var k := 7
		var step := 6 * k
		var letters := "LOSER"
		for i in letters.length():
			var t := PixelText.new()
			t.style = PixelText.Style.SLAM
			t.k = k
			t.depth = 4
			t.align = 0
			t.text = letters[i]
			t.base = Color("#8b705b")
			t.hi = Color("#a8896f")
			t.lo = Color("#6e5848")
			t.shadow = Color("#100d0d")
			var cx := 320 - 2 * step + i * step
			var land := Vector2(cx - floorf(PixelText.text_w(letters[i]) * k / 2.0), 66 + [0, 6, 2, 9, 4][i]) * 3.0
			t.position = land - Vector2(0, 60)
			t.modulate.a = 0.0
			%LoseWord.add_child(t)
			tw.tween_property(t, "modulate:a", 1.0, 0.01)
			tw.tween_property(t, "position", land, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(%FinishPill, "modulate:a", 1.0, 0.2)
	tw.tween_interval(1.2)
	await tw.finished
	_result_playing = false


func _sfx(key: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.sfx(key)


func _sfx_at(key: String, db: float, pitch := 1.0) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.sfx(key, db, pitch)


## Last Heat: on the player's turn with 1 Heat left, its flame blinks; dropping to 1 dings once.
func _warn_last_heat(d: Duel, pips: Array) -> void:
	var heat := d.player.heat
	var live := d.phase == "player" and not d.over()
	if live and heat == 1 and _prev_heat > 1:
		_sfx_at(last_heat_sfx, last_heat_db, last_heat_pitch)
	_prev_heat = heat
	var blink := live and heat == 1 and not pips.is_empty()
	if blink and _heat_blink == null:
		var flame: Control = pips[0]
		_heat_blink = create_tween().set_loops()
		_heat_blink.tween_property(flame, "modulate", Color(1.6, 1.3, 1.0), last_heat_blink * 0.5) \
				.set_trans(Tween.TRANS_SINE)
		_heat_blink.tween_property(flame, "modulate", Color(1, 1, 1, 0.35), last_heat_blink * 0.5) \
				.set_trans(Tween.TRANS_SINE)
		_heat_blink.parallel().tween_property(%HeatText, "modulate", Color(1.0, 0.75, 0.55), last_heat_blink * 0.5)
	elif not blink and _heat_blink != null:
		_heat_blink.kill()
		_heat_blink = null
		for p: Control in pips:
			p.modulate = Color.WHITE
		%HeatText.modulate = Color.WHITE


## Intent (HUD v2): a big diamond with the main number (red attack, blue block, purple status),
## the intent name in gold beside it and the extra parts as small icons under the name.
func _fill_intent(it: IntentDef) -> void:
	for c in %IntentParts.get_children():
		c.queue_free()
	var main_color := Pal.PURPLE
	var main_value := it.status_amount
	if it.has_attack():
		main_color = Pal.RED
		main_value = duel.pressure_from("enemy", it.attack)
	elif it.block > 0:
		main_color = Pal.BLUE
		main_value = it.block
	%IntentDiamond.fill = main_color
	%IntentValue.text = str(main_value)
	%IntentName.text = it.label.to_upper()
	var said: PackedStringArray = []
	# The diamond shows the main number; the parts row lists only the extras beside it.
	if it.has_attack():
		var v := duel.pressure_from("enemy", it.attack)
		%IntentParts.add_child(Ui.icon("pressure", Pal.RED, 1.3))
		said.append("deal %d Pressure" % v)
	if it.block > 0:
		%IntentParts.add_child(_intent_part("composure", Pal.BLUE, it.block) if it.has_attack() else Ui.icon("composure", Pal.BLUE, 1.3))
		said.append("gain %d Composure" % it.block)
	if it.has_status():
		var on_player := it.status_target == IntentDef.StatusTarget.PLAYER
		%IntentParts.add_child(_intent_part(it.status, Pal.PURPLE if on_player else Pal.GREEN, it.status_amount))
		said.append("%s %s %d" % ["give you" if on_player else "gain", StatusDefs.display_name(it.status), it.status_amount])
	_tip(%Intent, "Intent: %s" % it.label, "%s will %s." % [duel.enemy_def.name, ", ".join(said)], "taunt")
func _intent_part(icon_name: String, color: Color, n: int) -> Control:
	var row := Ui.hbox(0.1)
	row.add_child(Ui.icon(icon_name, color, 1.3))
	row.add_child(Ui.outlined(str(n), 1.0, Pal.CREAM, 0.1))
	return row


func _fill_statuses(box: HBoxContainer, f: Duel.Fighter) -> void:
	for c in box.get_children():
		c.queue_free()
	for id: String in f.statuses:
		var n: int = f.statuses[id]
		var chip := Ui.status_chip(id, n)
		_tip(chip, "%s %d" % [StatusDefs.display_name(id), n], StatusDefs.ALL[id].text.replace("X", str(n)), id)
		box.add_child(chip)



# ================================================================ stations

const STATION_GAP_EM := 0.9
const CARD_W_EM := 7.4
const CARD_H_EM := 6.4
## Visible strip of a covered card (name + tag icon).
const BAND_EM := 1.75
## Rival face-down stations (card backs fanned down like the player's stacks).
const RIVAL_BACK_W_EM := 4.9
const RIVAL_BACK_H_EM := 6.6
const RIVAL_BACK_STEP_EM := 1.15
## Top face-down card of each rival station (for the drop animation).
var _rival_tops := {}
## Light tag colors get ink text, dark ones cream.
const DARK_TAGS: PackedStringArray = ["VEGGIE", "SPICE", "SAUCE"]
## Recipe Book chapter ribbon colors (Recipe Book v2 board).
const BOOK_COLORS := {basics = Color("#3f7fae"), grill = Color("#d9a42a"), comfort = Color("#2f8a86"), bakery = Color("#b0566e")}


## The rival's side, face down (GRAND_DESIGN §3.5): how many cards sit on each station and in
## its hand, and its Heat. Never which cards: the dish shows only when it is served.
func _refresh_rival_kitchen() -> void:
	var k := duel.kitchen("enemy")
	_rival_tops.clear()
	for i in Duel.STATIONS:
		var slot: Control = %RivalSlot1 if i == 0 else %RivalSlot2
		for c in slot.get_children():
			slot.remove_child(c)
			c.queue_free()
		var n := k.stack(i).size()
		# Marco's Showtime (LEVEL_DESIGN.md §3.1): a held stack glows gold before it lands.
		var glow := duel.showtime_ready(i)
		# Face-down cards fanned left to right across the tray (only the count is public).
		var step := minf(rival_back_step, (slot.size.x - rival_back_size.x) / maxf(1.0, n - 1))
		var x0 := (slot.size.x - rival_back_size.x - step * maxi(n - 1, 0)) / 2.0
		for j in n:
			var back := _rival_back(Pal.RED_DARK, Pal.GOLD if glow else Pal.INK, j)
			back.size = rival_back_size
			back.position = Vector2(x0 + step * j, (slot.size.y - rival_back_size.y) / 2.0)
			back.rotation_degrees = (j - (n - 1) / 2.0) * 3.0
			if j == n - 1:
				var q := Ui.label("?", 1.8, Pal.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
				q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				back.add_child(q)
				_rival_tops[i] = back
			slot.add_child(back)
		if glow:
			var sh := Ui.label("SHOWTIME!", 0.85, Pal.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
			sh.position = Vector2(0, -Pal.em(1.2))
			slot.add_child(sh)
		var chip: Control = %RivalChip1 if i == 0 else %RivalChip2
		chip.visible = n > 0
		(%RivalChipCount1 if i == 0 else %RivalChipCount2).text = str(n)
		_tip(slot, "%s's station %d" % [duel.enemy_def.name, i + 1],
				"%d card%s, face down. You see the dish only when it is served.%s" % [n, "" if n == 1 else "s",
				"\nSHOWTIME: held since last turn, Serving it hits +%d." % duel.enemy_def.showtime_bonus if glow else ""], "serve")
	%RivalHand.text = str(k.hand.size())
	%RivalHeat.text = "%d/%d" % [duel.enemy.heat, k.max_heat + (duel.enemy_def.phase2_heat if duel.in_phase2() else 0)]
	# Bruno: the Grill flare countdown in phase 1, SERIOUS in phase 2 (LEVEL_DESIGN.md §3.3).
	var flare := duel.flare_in()
	%RivalGimmick.visible = flare > 0 or (duel.in_phase2() and duel.has_phase2())
	%RivalGimmick.text = ("Flare in %d" % flare) if flare > 0 else "SERIOUS"
	%RivalGimmick.add_theme_color_override("font_color", Pal.GOLD if flare > 1 else Pal.RED)
	%RivalDrawCount.text = str(k.draw_pile.size())


func _rival_back(bg: Color, border: Color, index: int) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Ui.box(bg, border, 0.14, 0.3, 0.0))
	p.position = Vector2(0, Pal.em(RIVAL_BACK_STEP_EM) * index)
	p.size = Vector2(Pal.em(RIVAL_BACK_W_EM), Pal.em(RIVAL_BACK_H_EM))
	return p


func _refresh_stations() -> void:
	_cols.clear()
	var combo := duel.combo()
	# Combo Stack: one Counter across both boards; the tickets, slots and bells are the old layout.
	for n: Control in [%Ticket1, %Ticket2, %StationsRow, %Bell1, %Bell2, %StationBoard1, %StationBoard2]:
		n.visible = not combo
	for n: Control in [%Counter, %CounterMarks, %ComboScore, %OvercookBox, %CounterBell, %CounterBellCost, %CounterServeLabel]:
		n.visible = combo
	if combo:
		_refresh_counter()
		_highlight_stations(-1)
		return
	for i in Duel.STATIONS:
		var slot := _station_slot(i)
		for c in slot.get_children():
			slot.remove_child(c)
			c.queue_free()
		var frame := _station_column(i)
		slot.add_child(frame)
		frame.position = Vector2.ZERO
		frame.size = slot.size
		_cols.append(frame)
		_fill_ticket(i, duel.ticket(i))
		_refresh_bell(i)
	_highlight_stations(-1)


# ---------------------------------------------------------------- Combo Stack Counter (GDD §4.3)

## Bracket colors for dishes on the Counter, in order.
## The last Counter Serve's score (combo_scored comes right before dish_revealed).
var _last_combo := {}
const DISH_COLORS: Array[Color] =[Color("#e8b54a"), Color("#5fb0d8"), Color("#e0705a"), Color("#7ac36a"), Color("#b98ad6")]


## Left edge of card `k` of `n` on the Counter (local to %Counter). Cards sit side by side
## (`counter_step` apart) and overlap once the row would not fit; the newest is always fully visible.
func _counter_x(k: int, n: int) -> float:
	var step := counter_step
	if n > 1:
		step = minf(step, (%Counter.size.x - 8.0 - counter_card_size.x) / float(n - 1))
	return k * step


## Right edge of card `k`'s visible part.
func _counter_x_end(k: int, n: int) -> float:
	if k == n - 1:
		return _counter_x(k, n) + counter_card_size.x
	return _counter_x(k, n) + minf(counter_card_size.x, _counter_x(k + 1, n) - _counter_x(k, n))


## The Counter card nodes, in order (the Serve count-up lifts them).
var _counter_cards: Array[Control] = []


## Layout D Counter: one card row, a gold bracket + "Name +Mult" tag over each dish and a Link
## circle under every shared card (%CounterMarks draws those).
func _refresh_counter() -> void:
	var holder: Control = %Counter
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	_counter_cards.clear()
	var st := duel.stack(0)
	var n := st.size()
	var w := counter_card_size.x
	if n == 0:
		var ph := HudKit.Dashed.new()
		var hint := Ui.label("Drop ingredients here", 0.7, Pal.HUD_DASH, HORIZONTAL_ALIGNMENT_CENTER)
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		ph.add_child(hint)
		ph.position = Vector2(0, counter_card_top)
		ph.size = counter_card_size
		holder.add_child(ph)
	var sc := duel.combo_score()
	for k in n:
		var card := _stack_card(st[k], k == n - 1 or _counter_x(k + 1, n) - _counter_x(k, n) >= w)
		card.position = Vector2(_counter_x(k, n), counter_card_top)
		card.size = counter_card_size
		holder.add_child(card)
		_counter_cards.append(card)
		if st[k].uid == _placed_uid:
			card.pivot_offset = Vector2(card.size.x / 2.0, card.size.y)
			card.scale = land_squash
			create_tween().tween_property(card, "scale", Vector2.ONE, land_spring_time).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# Dish brackets + Link circles (drawn), with an invisible hover area per dish for its tooltip.
	var marks: Array = []
	var dishes: Array = sc.dishes
	for di in dishes.size():
		var dish: Dictionary = dishes[di]
		var r: RecipeDef = dish.recipe
		var x0 := _counter_x(dish.from, n)
		var x1 := _counter_x_end(dish.to, n)
		marks.append({x0 = x0, x1 = x1, name = r.name, mult = r.combo_mult()})
		var hit := Control.new()
		hit.position = Vector2(x0, 0)
		hit.size = Vector2(x1 - x0, counter_card_top - 2.0)
		var reaction := duel.cuisine_reaction(r)
		_tip(hit, r.name, "Base +%d · Mult +%d · %s%s" % [r.combo_base(), r.combo_mult(), RecipeDef.cuisine_name(r.cuisine),
				"\n" + _cuisine_line(reaction) if reaction != "" else ""], "book")
		holder.add_child(hit)
	var link_x := PackedFloat32Array()
	for i in sc.links:
		link_x.append((_counter_x(i, n) + _counter_x_end(i, n)) / 2.0)
	var cm: CounterMarks = %CounterMarks
	cm.card_top = counter_card_top
	cm.card_height = counter_card_size.y
	cm.set_marks(marks, link_x)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	frame.set_meta("holder", holder)
	frame.set_meta("station", 0)
	# _cols holds the Counter's frame so the old helpers (serve_rect, highlights) find it.
	holder.add_child(frame)
	holder.move_child(frame, 0)
	frame.position = Vector2.ZERO
	frame.size = holder.size
	_cols.append(frame)


## Menu Board (GDD §4.5): the tickets on the rail and their tooltips.
func _refresh_menu_board() -> void:
	var board: MenuBoard = %MenuBoard
	var d := duel
	board.visible = d.combo() and not d.over()
	if not board.visible:
		return
	var k := d.kitchen("player")
	board.refresh(k.recipes, d.stack(0), d.hand, d.player.heat - (0 if k.served_this_turn else Duel.SERVE_COST))
	var hits := board.tickets()
	for i in hits.size():
		var r: RecipeDef = board.entries[i].recipe
		var steps := PackedStringArray()
		for j in r.requires.size():
			steps.append("%d. %s" % [j + 1, _step_text(r.requires[j])])
		_tip(hits[i], r.name, "%s\nMult +%d · Base +%d" % ["\n".join(steps), r.combo_mult(), r.combo_base()], "book")


## "Egg", or "any Veggie (Tomato, Onion, Mushroom)".
func _step_text(req: String) -> String:
	if req.begins_with("card:"):
		return _req_name(req)
	var names := PackedStringArray()
	for c: CardDef in GameDB.all("cards"):
		if c.tags.has(req):
			names.append(c.name)
	return "any %s (%s)" % [_req_name(req), ", ".join(names)]


## A Menu Board ticket under the pointer numbers its cards in the hand, over the usual hints.
func _on_ticket_pointed(entry: Dictionary) -> void:
	if entry.is_empty() or duel == null or duel.phase != "player":
		_refresh_hints(duel != null and duel.phase == "player")
		return
	for v in _views:
		var i: int = entry.uids.find(v.card.uid)
		v.set_hint(str(i + 1) if i >= 0 else "")


## Recipe hints (GDD §4.5): number the hand cards in the order that cooks the most dishes this
## turn (Duel.combo_plan), so a new player sees which order makes the Mult grow.
func _refresh_hints(live: bool) -> void:
	var order := {}
	if recipe_hints and teach_order and live and duel.combo():
		var plan := duel.combo_plan()
		for i in plan.uids.size():
			order[plan.uids[i]] = i + 1
	for v in _views:
		v.set_hint(str(order[v.card.uid]) if order.has(v.card.uid) else "")


## Live score (Base × Mult = damage), dish list, Overcook meter, Clear, bell and the rival's intent.
func _refresh_combo_hud() -> void:
	var d := duel
	%RivalIntentBubble.visible = d.combo() and d.rival_intent != "" and not d.over()
	if %RivalIntentBubble.visible:
		var what: String = {knock = "KNOCK! -%d cards" % d.knock_cards, splash = "SPLASH! +%d Overcook" % d.splash_overcook,
				heckle = "HECKLE! No Chain"}.get(d.rival_intent, d.rival_intent)
		%RivalIntentText.text = what
		_tip(%RivalIntentBubble, "Next rival turn", "%s plans to %s. Serve first to dodge it." % [d.enemy_def.name,
				{knock = "knock the top %d cards off your Counter" % d.knock_cards,
				splash = "splash your Counter (+%d Overcook)" % d.splash_overcook,
				heckle = "heckle you: your next Serve gets no Chain bonus"}.get(d.rival_intent, d.rival_intent)], "taunt")
	%CounterClear.visible = d.combo() and d.phase == "player" and not d.stack(0).is_empty()
	if not d.combo():
		return
	var k := d.kitchen("player")
	_refresh_bell(0)
	%CounterClear.disabled = k.moved_this_turn
	_tip(%CounterClear, "Clear the Counter", "Throw every card on it into the discard pile and reset Overcook. Free, once per turn.", "discard")
	var sc := d.combo_score()
	if not _counting:
		%ComboBase.text = str(sc.base)
		%ComboMult.text = _mult_text(sc.mult)
		%ComboScoreText.text = str(sc.hit)
	var parts := PackedStringArray()
	for dish: Dictionary in sc.dishes:
		parts.append(dish.recipe.name)
	var extra := PackedStringArray()
	if sc.links.size() > 0:
		extra.append("%d Link%s" % [sc.links.size(), "s" if sc.links.size() > 1 else ""])
	if sc.chains > 0:
		extra.append("%d Chain" % sc.chains)
	if k.heckled:
		extra.append("Heckled")
	if k.signature_armed:
		extra.append("Signature x2")
	# What the Counter's tail is half-way through, and the step it needs next.
	var b := RecipeMatch.building(k.recipes, d.stack(0))
	if b.recipe != null:
		var r: RecipeDef = b.recipe
		var need: String = _req_name(b.next) if b.next.begins_with("card:") else "any " + _req_name(b.next)
		extra.insert(0, "%s %d/%d, next: %s" % [r.name, b.done, r.requires.size(), need])
	var head := " + ".join(parts) if not parts.is_empty() else ("" if b.recipe != null else \
			("No dish yet" if sc.cards > 0 else "Ingredients in recipe order make dishes"))
	%ComboDishes.text = head + (" · " if head != "" and not extra.is_empty() else "") + " · ".join(extra)
	_tip(%ComboScore, "Combo", "Base = Quality of every card + each dish's base.\nMult = 1 + each dish's Mult + 1 per Link, ×1.5 per Chain.\nDamage = Base × Mult (after statuses and the rival's taste).", "serve")
	var meter: OvercookMeter = %OvercookBox
	meter.cap = d.overcook_cap
	meter.value = k.overcook
	meter.fire = d.on_fire()
	meter.caption = "ON FIRE!" if meter.fire else "Overcook"
	# On Fire: the screen's edges pulse red, and the alarm rings once as it starts.
	var fire := meter.fire and not d.over()
	%EdgeWarning.active = fire
	if fire and not _was_fire:
		_sfx_at(fire_alarm_sfx, fire_alarm_db)
	_was_fire = fire
	_tip(%OvercookBox, "Overcook", "+1 per card, +%d at the start of your turn while the Counter holds cards. At %d the Counter is On Fire: End Turn burns it (-%d Confidence). Serve or Clear resets it." % [
			d.hold_overcook, d.overcook_cap, d.burn_penalty], "heat")


static func _mult_text(m: float) -> String:
	return str(roundi(m)) if is_equal_approx(m, roundf(m)) else "%.2f" % m


## A Counter Serve: the formula slams over the board.
func _on_combo_scored(side: String, sc: Dictionary) -> void:
	if side != "player":
		return
	_last_combo = sc
	(%MenuBoard as MenuBoard).stamp(sc.dishes.map(func(x: Dictionary) -> RecipeDef: return x.recipe))
	if _counted:
		_counted = false
		return
	var at: Vector2 = %ComboScore.get_global_rect().get_center()
	_float(at + Vector2(0, -Pal.em(2.0)), "%d × %s" % [sc.base, _mult_text(sc.mult)], Pal.GOLD, 2.0, "serve")


func _on_disruption(kind: String, amount: int) -> void:
	if amount == 0:
		_toast("%s missed!" % kind.capitalize())
		return
	match kind:
		"knock":
			_toast("%s knocks %d cards off your Counter!" % [duel.enemy_def.name, amount])
		"splash":
			_toast("%s splashes your Counter: +%d Overcook!" % [duel.enemy_def.name, amount])
		"heckle":
			_toast("%s heckles you: no Chain on your next Serve." % duel.enemy_def.name)
	_bump(%Board, 1.04)


func _station_slot(i: int) -> Control:
	return %StationSlot1 if i == 0 else %StationSlot2


func _station_board(i: int) -> TextureRect:
	return %StationBoard1 if i == 0 else %StationBoard2


## The stack on the cutting board (solitaire). The Order Ticket is the paper sprite beside it and
## Serve is the bell; this column only holds the cuisine chip, the cards and Clear.
func _station_column(i: int) -> PanelContainer:
	var d := duel
	var st := d.stack(i)
	var tk := d.ticket(i)
	var col := Ui.vbox(0.25)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.custom_minimum_size.x = Pal.em(CARD_W_EM)
	# Cuisine (GDD §4.11): the chip shows before you Serve, so the choice is always informed.
	var recipe: RecipeDef = tk.recipe
	var reaction := duel.cuisine_reaction(recipe) if recipe else ""
	if reaction != "":
		var chip_row := Ui.hbox(0.2)
		chip_row.add_child(_cuisine_chip(reaction, 0.6))
		col.add_child(chip_row)

	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := st.size()
	holder.custom_minimum_size = Vector2(Pal.em(CARD_W_EM), Pal.em(CARD_H_EM) + Pal.em(BAND_EM) * maxi(n - 1, 0))
	if n == 0:
		var ph := HudKit.Dashed.new()
		var hint := Ui.label("+", 2.0, Pal.HUD_DASH, HORIZONTAL_ALIGNMENT_CENTER)
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ph.add_child(hint)
		ph.position = Vector2.ZERO
		ph.size = Vector2(Pal.em(CARD_W_EM), Pal.em(CARD_H_EM))
		holder.add_child(ph)
	for k in n:
		var card := _stack_card(st[k], k == n - 1)
		card.position = Vector2(0, Pal.em(BAND_EM) * k)
		card.size = Vector2(Pal.em(CARD_W_EM), Pal.em(CARD_H_EM))
		holder.add_child(card)
		if st[k].uid == _placed_uid:
			# Just dropped: lands squashed and springs back (the drop burst is DuelUI._land()).
			card.pivot_offset = Vector2(card.size.x / 2.0, card.size.y)
			card.scale = land_squash
			create_tween().tween_property(card, "scale", Vector2.ONE, land_spring_time).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	col.add_child(holder)

	if n > 0 and d.phase == "player":
		var clear := Button.new()
		clear.text = "Clear"
		Ui.style_button(clear, Pal.HUD_EMPTY, Pal.HUD_MUTED, 0.65, 0.4, 0.2)
		_square_button(clear, Pal.HUD_EMPTY)
		clear.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		clear.disabled = d.moved_this_turn
		clear.pressed.connect(func() -> void: if not _locked(): _report(duel.clear_station(i)))
		_tip(clear, "Clear station", "Throw this whole stack into the discard pile. Free, but uses your one move this turn.", "discard")
		col.add_child(clear)

	var frame := Ui.panel(Ui.pad(StyleBoxEmpty.new(), 0.25, 0.25), col)
	frame.set_meta("holder", holder)
	frame.set_meta("station", i)
	return frame


## Order Ticket (ref 7) on the pinned paper sprite: one tag chip per recipe step (done / next /
## todo), a stamp when the dish is complete. Name, order and state live in the tooltip.
func _fill_ticket(i: int, tk: Dictionary) -> void:
	var state: String = tk.state
	var recipe: RecipeDef = tk.recipe
	var paper: TextureRect = %Ticket1 if i == 0 else %Ticket2
	var box: VBoxContainer = %TicketSteps1 if i == 0 else %TicketSteps2
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	for s: Dictionary in tk.steps:
		var row := Ui.hbox(0.0)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(_step_chip(s.req, s.state, ticket_icon_em))
		box.add_child(row)
	if tk.steps.is_empty():
		var q := Ui.label("?" if state == "improvised" else "", 2.0, Pal.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		box.add_child(q)
	var stamp: TextureRect = %Stamp1 if i == 0 else %Stamp2
	stamp.visible = state == "perfect" or state == "cooked"
	stamp.texture = stamp_perfect if state == "perfect" else stamp_cooked
	paper.modulate.a = 0.6 if state == "empty" else 1.0

	var title := "Order Ticket"
	var line := ""
	match state:
		"empty":
			line = "Drop an ingredient on the board."
		"building":
			line = "Next: %s" % _req_name(tk.steps[mini(duel.stack(i).size(), tk.steps.size() - 1)].req)
		"perfect":
			line = "Perfect order x%s" % Duel.PERFECT_ORDER_MULT
		"cooked":
			line = "Out of order x1"
		"improvised":
			title = "???"
			line = "No recipe: %d Pressure" % (2 * duel.stack(i).size())
	if tk.garnish > 0:
		line += " · +%d Garnish" % tk.garnish
	if recipe:
		title = recipe.name
		var seq: PackedStringArray = []
		for r in recipe.requires:
			seq.append(_req_name(r))
		line = "%s\n%s.\nOrder: %s.\nKind: %s." % [line, recipe.text, " > ".join(seq), RecipeDef.cuisine_name(recipe.cuisine)]
		var reaction := duel.cuisine_reaction(recipe)
		if reaction != "":
			line += "\n" + _cuisine_line(reaction)
	_tip(paper, title, line, "book")


## Serve bell: gold and ringing when this station can be served, dull otherwise.
func _refresh_bell(i: int) -> void:
	var bell: TextureButton = serve_button(i)
	var ok: bool = duel.phase == "player" and not duel.stack(i).is_empty() and duel.can_serve(i).ok
	bell.disabled = not ok
	bell.texture_normal = bell_ready if ok else bell_idle
	bell.texture_hover = bell_ready if ok else bell_idle
	bell.modulate = Color(1.25, 1.1, 0.7) if ok and duel.signature_armed else (Color.WHITE if ok else Color(1, 1, 1, 0.75))
	_tip(bell, "Serve x2" if duel.signature_armed else "Serve", Keywords.BASE.Serve.text, "serve")


## WEAK! / HOME / KNOWN chip for a cuisine reaction (GDD §4.11).
func _cuisine_chip(kind: String, size_em := 0.6) -> Control:
	match kind:
		"weak":
			return HudKit.tag("WEAK! +%d" % duel.weakness_bonus, Pal.GREEN, Pal.CREAM, size_em)
		"home":
			return HudKit.tag("HOME -%d" % duel.specialty_penalty, Pal.HUD_EMPTY, Pal.CREAM, size_em)
		"known":
			return HudKit.tag("KNOWN -%d" % duel.specialty_penalty, Pal.PURPLE, Pal.CREAM, size_em)
	return Control.new()


func _cuisine_line(kind: String) -> String:
	var n := duel.enemy_def.name
	match kind:
		"weak":
			return "%s can't cook this: +%d Pressure, %s is Stumped (-%d Heat next turn), +%d Hype." % [
					n, duel.weakness_bonus, n, duel.stumped_heat, duel.weakness_hype]
		"home":
			return "%s cooks this every day: -%d Pressure." % [n, duel.specialty_penalty]
		"known":
			return "%s came prepared for your Reputation: -%d Pressure." % [n, duel.specialty_penalty]
	return ""


## Rival cuisine badge (GDD §4.11): Home always, Weak once discovered ("???" before, with the
## pre-duel hint as the tooltip), and whether they know your Reputation.
func _fill_rival_cuisine() -> void:
	var box: HBoxContainer = %RivalCuisine
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var e := duel.enemy_def
	box.visible = e.specialty != RecipeDef.HOME or e.weakness != RecipeDef.HOME
	if not box.visible:
		return
	if e.specialty != RecipeDef.HOME:
		var home := _emblem_chip("HOME", e.specialty, Pal.HUD_EMPTY)
		_tip(home, "Home: %s" % RecipeDef.cuisine_name(e.specialty), _cuisine_line("home"), "book")
		box.add_child(home)
	var w := duel.rival_weakness()
	if duel.weakness_studied():
		var st := _emblem_chip("STUDIED", "unknown", Pal.INK)
		_tip(st, "Studied", "%s has learned your trick: no weakness left this duel." % e.name, "book")
		box.add_child(st)
	elif w != "":
		var known := almanac_keeper != null and almanac_keeper.almanac.knows_weakness(e.id, w)
		var weak := _emblem_chip("WEAK", w if known else "unknown", Pal.GREEN if known else Pal.INK)
		_tip(weak, "Weakness", _cuisine_line("weak") if known else
				("\"%s\"\nServe the right kind of dish to find out." % e.weakness_hint if e.weakness_hint != "" else "Serve the right kind of dish to find out."), "book")
		box.add_child(weak)
	var rep := duel.known_cuisine()
	if rep != "":
		var kn := _emblem_chip("KNOWS", rep, Pal.PURPLE)
		_tip(kn, "Your Reputation", "You are known for %s food. %s" % [RecipeDef.cuisine_name(rep), _cuisine_line("known")], "book")
		box.add_child(kn)


## Cuisine badge: the cuisine emblem (pixel art) and one short word; details in the tooltip.
## Canvas intent box (duel_hud.html rivalPanel): a dark well, the cuisine emblem over its word.
## `bg` tints the well (Home grey, Weak green once known).
func _emblem_chip(word: String, cuisine: String, bg: Color) -> PanelContainer:
	var row := Ui.vbox(0.0)
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := Ui.icon("cuisine:" + cuisine, Color.WHITE, cuisine_emblem_px / Pal.EM)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := Ui.label(word, 0.9, Color("#c3a284"), HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_size_override("font_size", 15)
	row.add_child(l)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1d1817").lerp(bg, 0.18)
	sb.border_color = Color("#100d0d")
	sb.border_width_top = 3
	sb.content_margin_top = 6
	sb.content_margin_bottom = 3
	sb.anti_aliasing = false
	var p := Ui.panel(sb, row)
	p.custom_minimum_size = Vector2(114, 84)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## A cuisine reaction lands: popup over the rival, a matching emote.
func _on_cuisine_reacted(side: String, _recipe: RecipeDef, kind: String) -> void:
	if side != "player":
		return
	match kind:
		"weak":
			_float(_anchor("enemy") + Vector2(0, -Pal.em(3.0)), "THEY'VE NEVER TASTED THIS!", Pal.GREEN, 1.3, "", 0.05)
			_emote.pop("shocked")
		"home":
			_float(_anchor("enemy") + Vector2(0, -Pal.em(3.0)), "SEEN IT BEFORE.", Pal.HUD_MUTED, 1.2, "", 0.05)
			_emote.pop("smug")
		"known":
			_float(_anchor("enemy") + Vector2(0, -Pal.em(3.0)), "THEY CAME PREPARED.", Pal.PURPLE, 1.2, "", 0.05)
			_emote.pop("smug")


func _req_name(req: String) -> String:
	if req.begins_with("card:"):
		var def := GameDB.card(req.substr(5))
		return def.name if def else req
	return req.capitalize()


func _req_tag(req: String) -> String:
	if req.begins_with("card:"):
		var def := GameDB.card(req.substr(5))
		return def.first_tag() if def else ""
	return req


func _step_chip(req: String, state: String, icon_em := 0.95) -> Control:
	var tag := _req_tag(req)
	var done := state == "done"
	var bg := Pal.tag_color(tag) if done else Pal.CREAM
	var border := Pal.ORANGE if state == "next" else Pal.INK
	var fg := (Pal.CREAM if tag in DARK_TAGS else Pal.INK) if done else Pal.tag_color(tag)
	# Pixel art keeps its own colors (fg only tints the flat SVG fallback).
	var pic := Ui.icon(req if req.begins_with("card:") else tag, fg if not Ui.is_pixel_icon(tag) else Color.WHITE, icon_em)
	var chip := Ui.panel(Ui.pad(Ui.box(bg, border, 0.16 if state == "next" else 0.1, 0.25, 0.0), 0.12, 0.08), pic)
	if state == "todo":
		chip.modulate.a = 0.4
	elif state == "next":
		var tw := chip.create_tween().set_loops()
		tw.tween_property(chip, "modulate:a", 0.45, 0.5)
		tw.tween_property(chip, "modulate:a", 1.0, 0.5)
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	_tip(chip, _req_name(req), "Recipe step: %s (%s)." % [_req_name(req), state], tag)
	return chip


## One card in a station. Covered cards show only the band (name + tag icon); the top card is
## fully open with a gold frame (it is the one you can drag to another station).
func _stack_card(c: CardInstance, top: bool) -> PanelContainer:
	# Card v3 in small (art/focus_mockup step 4): tag-colored rim, dark face, cream name banner
	# with the tag icon (the strip a covered card shows), and on the top card the picture on a
	# radial window plus its Quality.
	var tag := c.def.first_tag()
	var rim := Pal.tag_color(tag)
	var rim_box := Ui.box(rim, Pal.HUD_INK, 0.16, 0.3, 0.18)
	Ui.pad(rim_box, 0.22, 0.22)
	var face_box := Ui.box(Color("#241d19"), Pal.HUD_INK, 0.1, 0.2, 0.0)
	var face := Ui.panel(face_box)
	face.clip_contents = true
	var vb := Ui.vbox(0.0)
	vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	face.add_child(vb)

	var banner_box := StyleBoxFlat.new()
	banner_box.bg_color = Pal.CARD_BANNER
	banner_box.border_color = Pal.HUD_INK
	banner_box.border_width_bottom = 2
	banner_box.anti_aliasing = false
	Ui.pad(banner_box, 0.3, 0.0)
	var row := Ui.hbox(0.2)
	var name := Ui.label(c.def.name, 0.9, Pal.HUD_INK)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name)
	row.add_child(Ui.icon(tag, Color.WHITE, 0.95))
	var banner := Ui.panel(banner_box, row)
	banner.custom_minimum_size.y = Pal.em(BAND_EM) - Pal.em(0.45)
	vb.add_child(banner)

	if top:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		grad.colors = PackedColorArray([rim.lerp(Color.WHITE, 0.45), rim, rim.darkened(0.45)])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.width = 64
		tex.height = 32
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.45)
		tex.fill_to = Vector2(1.1, 0.45)
		var art := Control.new()
		art.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg := TextureRect.new()
		bg.texture = tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Ui.fill(bg)
		art.add_child(bg)
		var center := CenterContainer.new()
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Ui.fill(center)
		center.add_child(Ui.ingredient_icon(c.def.id, Color.WHITE, 2.6))
		art.add_child(center)
		vb.add_child(art)
		var line := ColorRect.new()
		line.color = Pal.HUD_INK
		line.custom_minimum_size.y = 2
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(line)
		var q := Ui.hbox(0.15)
		q.add_child(Ui.icon("quality", Color.WHITE, 1.0))
		q.add_child(Ui.outlined(str(c.def.quality), 1.15, Pal.GOLD, 0.1))
		vb.add_child(q)
	var p := Ui.panel(rim_box, face)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	_tip(p, c.def.name, "%s · Quality %d%s" % [", ".join(c.def.tags), c.def.quality,
			"\nDrag onto another station to move it (once per turn)." if top and not duel.combo() else ""], tag)
	return p


## Station under the cursor, or -1. The whole cutting board (ticket and bell included) is the
## drop target, so the hand only has to reach the board, not the stack itself.
func _station_at(m: Vector2) -> int:
	if duel and duel.combo():
		return 0 if %Board.get_global_rect().grow(Pal.em(0.6)).has_point(m) else -1
	for i in _cols.size():
		if is_instance_valid(_cols[i]) and _station_board(i).get_global_rect().grow(Pal.em(0.6)).has_point(m):
			return i
	return -1


## Where the next card of a station lands (global rect).
func _next_card_rect(i: int) -> Rect2:
	if duel.combo():
		return _counter_card_rect(duel.stack(0).size(), duel.stack(0).size() + 1)
	var holder: Control = _cols[i].get_meta("holder")
	var n := duel.stack(i).size()
	var r := holder.get_global_rect()
	var s := holder.get_global_transform().get_scale().x
	return Rect2(r.position + Vector2(0, Pal.em(BAND_EM) * n * s), Vector2(Pal.em(CARD_W_EM), Pal.em(CARD_H_EM)) * s)


## Top card of a station (global rect), or an empty Rect2.
func _top_card_rect(i: int) -> Rect2:
	var n := duel.stack(i).size()
	if n == 0 or i >= _cols.size() or not is_instance_valid(_cols[i]):
		return Rect2()
	if duel.combo():
		return _counter_card_rect(n - 1, n)
	var holder: Control = _cols[i].get_meta("holder")
	var r := holder.get_global_rect()
	var s := holder.get_global_transform().get_scale().x
	return Rect2(r.position + Vector2(0, Pal.em(BAND_EM) * (n - 1) * s), Vector2(Pal.em(CARD_W_EM), Pal.em(CARD_H_EM)) * s)


## Card `k` of a Counter holding `n` cards (global rect).
func _counter_card_rect(k: int, n: int) -> Rect2:
	var holder: Control = %Counter
	var s := holder.get_global_transform().get_scale().x
	var p := holder.get_global_rect().position + Vector2(_counter_x(k, n), counter_card_top) * s
	return Rect2(p, counter_card_size * s)


## While dragging an ingredient: gold = starts or continues a recipe, orange = off path, grey = full
## (same colors as the targeting arrow, see _aim()).
## `over` is the station under the cursor (stronger highlight).
func _highlight_stations(over: int, card: CardInstance = null) -> void:
	for i in _cols.size():
		var frame := _cols[i]
		if not is_instance_valid(frame):
			continue
		var board: CanvasItem = %CounterSlab if duel.combo() else _station_board(i)
		if duel.combo():
			(%OvercookBox as OvercookMeter).preview = 1 if card != null else 0
		if card == null:
			frame.add_theme_stylebox_override("panel", Ui.pad(StyleBoxEmpty.new(), 0.25, 0.25))
			board.self_modulate = Color.WHITE
			continue
		var st := duel.stack(i)
		var color := Pal.GOLD
		if st.size() >= duel.kitchen("player").station_size:
			color = Color(Pal.INK, 0.5)
		elif duel.combo():
			# Gold when the card makes or grows a dish, orange when it is only filler.
			if duel.combo_score("player", card).dishes.size() <= duel.combo_score().dishes.size() \
					and not RecipeMatch.tail_accepts(duel.recipes, st, card):
				color = Pal.ORANGE
		elif not RecipeMatch.accepts_next(duel.recipes, st, card):
			color = Pal.ORANGE
		var on := i == over
		board.self_modulate = Color.WHITE.lerp(Color(color, 1.0) * 1.4, 0.35 if on else 0.12)
		var s := Ui.box(Color(color, 0.28 if on else 0.1), Color(color, 1.0 if on else 0.6), 0.2 if on else 0.12, 0.7, 0.0)
		frame.add_theme_stylebox_override("panel", Ui.pad(s, 0.25, 0.25))


func _serve(i: int) -> void:
	if _locked():
		return
	if duel.combo() and serve_countup and duel.can_serve(i).ok and not duel.stack(i).is_empty():
		_busy = true
		_hide_tip()
		await _combo_countup(duel.combo_score())
		_busy = false
		if duel == null:
			return
	_report(duel.serve(i))
	_strike = {}


# ---------------------------------------------------------------- Serve count-up (layout D)

## True while the tally runs (the live score stops following the Counter).
var _counting := false
## Last note of the tally's scale (-1 = none yet).
var _cu_step := -1
## Set after a count-up so _on_combo_scored does not float the formula a second time.
var _counted := false


func _cu_wait(t: float) -> void:
	var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE)
	(%ServeFx as ServeFx).speed = countup_hold_speed if held else 1.0
	await get_tree().create_timer(t / (countup_hold_speed if held else 1.0)).timeout


## The next note of the tally's scale.
func _cu_note() -> void:
	_cu_step += 1
	_cu_play(mini(_cu_step, countup_top_note))


## The slam lands on a full chord (do, mi, so) above the last note, so the scale resolves.
func _cu_chord() -> void:
	@warning_ignore("integer_division")
	var root := mini((_cu_step / 7 + 1) * 7, 14)
	for s in [root, root + 2, root + 4]:
		_cu_play(s)


func _cu_play(step: int) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_event("stack_note", {step = step, volume_db = countup_note_db})


func _cu_pop(c: Control, amount := 1.18) -> void:
	c.pivot_offset = c.size / 2.0
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * amount, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The Serve (GDD §4.5): count, charge, attack. Each card rises, lights and stays up while it adds its
## Quality to Base (blue); each dish hops and adds its Mult (red), then Links and Chains; the slot slams
## the damage. Light runs from the cards into an energy ball, and every card strikes on its own with its
## share of the hit (Duel.hit_shares). The Confidence bar shows a preview: duel.serve() runs once, when the
## last bolt lands. About 5 s for 7 cards; hold the mouse or Space for ×3.
func _combo_countup(sc: Dictionary) -> void:
	_counting = true
	_cu_step = -1
	var blue := Color("#7fc0ff")
	var red := Color("#ff7a66")
	var base := 0
	var mult := 1.0
	%ComboBase.text = "0"
	%ComboMult.text = "1"
	%ComboScoreText.text = "?"
	var st := duel.stack(0)
	var cards := _counter_cards.slice(0, st.size())
	var marks: CounterMarks = %CounterMarks
	var marks_y := marks.position.y
	create_tween().tween_property(marks, "position:y", marks_y - countup_rest, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for k in cards.size():
		_cu_raise(cards[k])
		var q: int = st[k].def.quality
		base += q
		_float(cards[k].get_global_rect().get_center() + Vector2(0, -counter_card_size.y * 0.6), "+%d" % q, blue, 1.7)
		%ComboBase.text = str(base)
		_cu_pop(%BaseBox)
		_cu_note()
		await _cu_wait(countup_card_time)
	for di in mini(sc.dishes.size(), marks.dishes.size()):
		var dish: Dictionary = sc.dishes[di]
		var r: RecipeDef = dish.recipe
		base += r.combo_base()
		mult += r.combo_mult()
		_float(marks.get_global_transform() * marks.tag_center(di) + Vector2(0, -Pal.em(1.2)), "+%d Mult" % r.combo_mult(), red, 1.6)
		%ComboBase.text = str(base)
		%ComboMult.text = _mult_text(mult)
		_cu_pop(%MultBox, 1.25)
		_cu_note()
		_cu_glow(marks, di)
		for k in range(dish.from, mini(dish.to + 1, cards.size())):
			_cu_hop(cards[k])
		await _cu_wait(countup_dish_time)
	for li in mini(sc.links.size(), marks.links.size()):
		mult += 1.0
		_float(marks.get_global_transform() * marks.link_center(li) + Vector2(0, -Pal.em(1.0)), "Link +1", red, 1.3)
		%ComboMult.text = _mult_text(mult)
		_cu_pop(%MultBox, 1.2)
		_cu_note()
		_cu_glow(marks, "link%d" % li)
		if sc.links[li] < cards.size():
			_cu_hop(cards[sc.links[li]])
		await _cu_wait(countup_link_time)
	for ci in int(sc.chains):
		mult *= 1.5
		_float(%MultBox.get_global_rect().get_center() + Vector2(0, -Pal.em(2.0)), "Chain ×1.5", red, 1.5)
		%ComboMult.text = _mult_text(mult)
		_cu_pop(%MultBox, 1.3)
		_cu_note()
		await _cu_wait(countup_link_time)
	# Slam: the real numbers (statuses, cuisine and Signature included) and the damage.
	%ComboBase.text = str(sc.base)
	%ComboMult.text = _mult_text(sc.mult)
	%ComboScoreText.text = str(sc.hit)
	_cu_pop(%ComboScoreText, 1.7)
	_cu_chord()
	_bump(%ComboScore, 1.08)
	_shake_board()
	await _cu_wait(countup_slam_time)
	if sc.hit > 0:
		await _cu_attack(sc, cards)
	_counting = false
	_counted = true
	marks.position.y = marks_y
	marks.modulate.a = 1.0


## A counted card springs up out of the row, lights and stays raised at countup_rest.
func _cu_raise(card: Control) -> void:
	card.pivot_offset = card.size / 2.0
	card.z_index = 1
	var tw := create_tween()
	tw.tween_property(card, "position:y", counter_card_top - countup_lift, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(card, "scale", Vector2.ONE * 1.14, 0.09)
	tw.parallel().tween_property(card, "modulate", Color(1.5, 1.42, 1.2), 0.09)
	tw.tween_property(card, "position:y", counter_card_top - countup_rest, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(card, "scale", Vector2.ONE * 1.03, 0.2)
	tw.parallel().tween_property(card, "modulate", Color(1.12, 1.1, 1.04), 0.25)
	tw.tween_callback(card.set_z_index.bind(0))


## A raised card hops (its dish or Link is being counted).
func _cu_hop(card: Control) -> void:
	var y := counter_card_top - countup_rest
	var tw := create_tween()
	tw.tween_property(card, "position:y", y - 14.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "position:y", y, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Charge the ball, then one bolt per card. Returns when the last bolt lands (the caller serves then).
func _cu_attack(sc: Dictionary, cards: Array) -> void:
	var sfx: ServeFx = %ServeFx
	var d := duel
	var st := duel.stack(0)
	var shares := duel.hit_shares()
	_cu_focus(true)
	var from: Array[Vector2] = []
	for c: Control in cards:
		from.append(c.get_global_rect().get_center())
	var at: Vector2 = %ComboScore.get_global_rect().get_center() + attack_ball_offset
	sfx.low = LuxeFx.low_quality
	sfx.charge(from, at, sc.hit, attack_charge_time, duel.player.stacks("burnt") > 0)
	_sfx("buff")
	await _cu_wait(attack_charge_time)
	if d != duel:
		return
	# The Signature keeps its own cutscene and lands as one giant hit.
	if duel.kitchen("player").signature_armed:
		sfx.release()
		_cu_focus(false)
		return
	# Who strikes: every card with a share, then the weakness / flat bonus as its own bolt.
	var shots: Array[Dictionary] = []
	for k in cards.size():
		if shares.cards[k] > 0:
			shots.append({card = cards[k], n = shares.cards[k], color = Pal.tag_color(st[k].def.first_tag()),
					icon = Ui.icon_tex("card:" + st[k].def.id)})
	if shares.bonus > 0:
		shots.append({card = null, n = shares.bonus, color = Pal.GREEN, icon = Ui.icon_tex("crown")})
	_strike = {shots = shots, shield = duel.enemy.composure, hp = duel.enemy.confidence, done = 0}
	var gap := minf(attack_gap, attack_max_time / maxf(1.0, shots.size()))
	var to: Vector2 = %RivalPortrait.get_global_rect().get_center()
	var left: int = sc.hit
	for i in shots.size():
		var s := shots[i]
		left -= s.n
		if is_instance_valid(s.card):
			_cu_lunge(s.card)
		sfx.fire(i, to, s.color.lightened(0.15), s.icon, sc.hit, float(left) / sc.hit)
		if i < shots.size() - 1:
			await _cu_wait(gap)
			if d != duel:
				return
	create_tween().tween_property(%CounterMarks, "modulate:a", 0.0, 0.12)
	# The used cards fly to the discard pile while the last bolt travels.
	for k in cards.size():
		_cu_discard(cards[k], 0.015 * k)
	while _strike.get("done", 0) < shots.size() and d == duel:
		await get_tree().process_frame
	_cu_focus(false)


## The struck values the rival's bar previews while bolts land ({} = none running).
var _strike := {}


func _cu_lunge(card: Control) -> void:
	var y := counter_card_top - countup_rest
	card.z_index = 1
	var tw := create_tween()
	tw.tween_property(card, "position:y", y - 34.0, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(card, "modulate", Color(1.7, 1.6, 1.3), 0.06)
	tw.tween_property(card, "position:y", counter_card_top, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(card, "modulate", Color(0.6, 0.57, 0.55), 0.16)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.16)


func _cu_discard(card: Control, delay: float) -> void:
	if not is_instance_valid(card):
		return
	var to: Vector2 = %DiscardPile.get_global_rect().get_center() - card.size / 2.0
	var tw := create_tween()
	tw.tween_interval(delay + 0.04)
	tw.tween_property(card, "global_position", to, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(card, "scale", Vector2.ONE * 0.4, 0.2)


## A bolt landed: the number, a small hit and the bar's preview. The last one belongs to duel.serve(),
## which lands the full-size hit (slam number, hitstop, big cue) in the same frame.
func _on_bolt_landed(i: int) -> void:
	if i < 0 or _strike.is_empty() or duel == null or i >= _strike.shots.size():
		return
	_strike.done += 1
	var n: int = _strike.shots[i].n
	var blocked := mini(_strike.shield, n)
	_strike.shield -= blocked
	_strike.hp = maxi(0, _strike.hp - (n - blocked))
	var bar := hp_bar("enemy")
	bar.ratio = float(_strike.hp) / duel.enemy.max_confidence
	bar.shield = _strike.shield
	bar.text = "%d/%d" % [_strike.hp, duel.enemy.max_confidence]
	var r: Rect2 = %RivalPortrait.get_global_rect()
	_hit_number(i, "-%d" % n, Color("#7fc0ff") if blocked == n else Pal.GOLD)
	_bump(%RivalPortrait, 1.12)
	if i >= _strike.shots.size() - 1:
		return
	if fx:
		fx.shake.add(attack_shake)
		fx.hud.pixel("hit_spark", r.get_center(), 1.0)
		fx.hud.burst("sparks", r.get_center(), _strike.shots[i].color, 0.5)
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_event("hit", {intensity = 0.1 + 0.3 * float(i) / _strike.shots.size(), semitones = i, volume_db = -4.0})


## One card's damage, in its own slot beside the rival (4 rows, then the next column) so a fast volley
## stays readable.
func _hit_number(i: int, text: String, color: Color) -> void:
	var l := Ui.outlined(text, 2.1, color, 0.12)
	%Floaters.add_child(l)
	l.reset_size()
	l.pivot_offset = l.size / 2.0
	@warning_ignore("integer_division")
	var col := (i / 4) % 2
	l.global_position = %RivalKitchen.get_global_rect().position + hit_number_at + Vector2(col * hit_number_step.x, (i % 4) * hit_number_step.y)
	l.scale = Vector2.ONE * 1.8
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.75)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)


## The hand and the Menu Board step back while the ball is up.
func _cu_focus(on: bool) -> void:
	var tw := create_tween().set_parallel()
	for c: Control in [%Hand, %MenuBoard]:
		tw.tween_property(c, "modulate", Color(0.5, 0.48, 0.48) if on else Color.WHITE, 0.2)


## The rival's Serve: one bolt from their tray to Apis, just before the damage lands.
func rival_windup() -> void:
	var sfx: ServeFx = %ServeFx
	sfx.speed = 1.0
	sfx.shoot(%RivalKitchen.get_global_rect().get_center(), %PlayerPortraitFrame.get_global_rect().get_center(), Pal.RED)
	await get_tree().create_timer(sfx.bolt_time).timeout


func _cu_glow(cm: CounterMarks, key: Variant) -> void:
	var tw := create_tween()
	tw.tween_method(cm.flash.bind(key), 0.0, 1.0, 0.08)
	tw.tween_method(cm.flash.bind(key), 1.0, 0.35, 0.3)


func _shake_board() -> void:
	var b: Control = %Board
	var p := b.position
	var tw := create_tween()
	for s in [8.0, -6.0, 4.0, -2.0, 0.0]:
		tw.tween_property(b, "position", p + Vector2(s, -s * 0.5), 0.035)
	tw.tween_property(b, "position", p, 0.02)


## S key: a finished dish first (Perfect, then Cooked), else the biggest stack.
func _best_station() -> int:
	var best := -1
	var best_key := [-1, -1]
	for i in duel.station_count():
		if not duel.can_serve(i).ok:
			continue
		var tk := duel.ticket(i)
		var rank: int = {perfect = 3, cooked = 2}.get(tk.state, 0)
		var key := [rank, duel.stack(i).size()]
		if key[0] > best_key[0] or (key[0] == best_key[0] and key[1] > best_key[1]):
			best_key = key
			best = i
	return best


## True while the player cannot act (intro, rival turn, a window open). The Coach waits for it.
func is_locked() -> bool:
	return _locked()


## Input is ignored while the announcer or a drag animation runs.
func _locked() -> bool:
	return duel == null or _busy or %Cookbook.visible or _announcer.visible or %FlowPick.visible or %Almanac.visible


func _pulse(node: CanvasItem, on: bool, current: Tween) -> Tween:
	if current and current.is_valid():
		current.kill()
	node.self_modulate = Color.WHITE
	if not on:
		return null
	var tw := create_tween().set_loops()
	tw.tween_property(node, "self_modulate", Color(1.35, 1.35, 1.35), 0.6)
	tw.tween_property(node, "self_modulate", Color.WHITE, 0.6)
	return tw


# ================================================================ hand

func _rebuild_hand(live: bool) -> void:
	for v in _views:
		v.queue_free()
	_views.clear()
	_hover = null
	var n := duel.hand.size()
	var deal := 0
	for i in n:
		var c := duel.hand[i]
		var k := i - (n - 1) / 2.0
		var v: CardView = CARD_VIEW.instantiate()
		%Hand.add_child(v)
		v.base_scale = hand_card_scale
		v.setup(c, live and duel.can_play(c.uid).ok, k > 0.5)
		v.set_face_down(_hand_face_down)
		_views.append(v)
	_layout_hand()
	for v in _views:
		if _prev_hand.has(v.card.uid):
			v.go_home(false)
		else:
			v.deal_in(deal * 0.07)
			deal += 1
	_prev_hand = {}
	for c in duel.hand:
		_prev_hand[c.uid] = true


## After FIGHT!: turn the face-down opening hand over, left to right.
func _flip_hand_up() -> void:
	_hand_face_down = false
	var i := 0
	for v in _views:
		if v.face_down:
			v.flip_up(i * intro_flip_stagger, intro_flip_time)
			i += 1
	if i > 0:
		await get_tree().create_timer((i - 1) * intro_flip_stagger + intro_flip_time).timeout


func _layout_hand() -> void:
	var n := _views.size()
	if n == 0:
		return
	var s := hand_card_scale
	var w: float = _views[0].size.x * s
	var h: float = _views[0].size.y * s
	var step := w * (1.0 - hand_overlap)
	var area: Vector2 = %Root.size
	if n > 1:
		step = minf(step, (area.x * hand_max_width - w) / (n - 1))
	var cx := area.x / 2.0 + Pal.em(hand_offset_em)
	var top := area.y + Pal.em(hand_sink_em) * s - h
	for i in n:
		var k := i - (n - 1) / 2.0
		var v := _views[i]
		v.home_pos = v.pose_at(Vector2(cx + k * step - w / 2.0, top + Pal.em(k * k * hand_arc_em) * s))
		v.base_y = v.pose_at(Vector2(0, top)).y
		v.home_rot = k * hand_fan_deg
		v.z_index = i


func _process(_delta: float) -> void:
	# The Pass HUD is fixed in the scene (art/the_pass/layout.json); only the emote bubble follows
	# the rival's head.
	%Rival.reset_size()
	_emote_holder.position = _anchor("enemy") + Vector2(Pal.em(2.6), Pal.em(0.9))
	_update_hover()
	_check_drag()
	if _almanac_queued and not _almanac_blocked():
		open_almanac()


## Safety net for the targeting arrow: it only shows while a card is held. A drag whose card was
## freed (the hand was rebuilt under it) is dropped.
func _check_drag() -> void:
	var arrow := %TargetArrow as TargetArrow
	if _drag.is_empty() or _drag.get("released", false):
		if arrow.visible:
			arrow.clear()
		return
	if not is_instance_valid(_drag.view):
		_drag_finish(-1, false, {})


## Hover is polled (not mouse_entered) so a lifted card does not flicker at its bottom edge.
func _update_hover() -> void:
	var target: CardView = null
	if _drag.is_empty() and _sdrag.is_empty() and not _busy and not %Cookbook.visible and not %Overlay.visible and not _announcer.visible and not %FlowPick.visible and not %Almanac.visible and not %CoursePath.visible:
		var m: Vector2 = _mouse
		var lift := Pal.em(CardView.HOVER_LIFT_EM)
		if _hover and is_instance_valid(_hover):
			var vr := _hover.visual_rect()
			var w := vr.size.x
			var h := vr.size.y
			var r := Rect2(vr.position.x - w * 0.05, vr.position.y - lift - h * 0.15, w * 1.1, h * 1.15 + lift + h)
			if r.has_point(m):
				target = _hover
		if target == null:
			for i in range(_views.size() - 1, -1, -1):
				if _views[i].visual_rect().has_point(m):
					target = _views[i]
					break
	if target == _hover:
		return
	if _hover and is_instance_valid(_hover):
		_hover.set_hovered(false)
	_hover = target
	if _hover:
		_hover.set_hovered(true)
		card_hovered.emit()


# ================================================================ input + drag

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_E:
				_end_turn()
			KEY_S:
				if not _locked():
					var best := _best_station()
					if best >= 0:
						_serve(best)
					else:
						_reject("Nothing to serve.")
		return
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _hover and not _locked():
		get_viewport().set_input_as_handled()
		var check := duel.can_play(_hover.card.uid)
		if not check.ok:
			_hover.shake()
			_reject(check.reason)
			return
		var m: Vector2 = _mouse
		_drag = {view = _hover, start = m, started = false, tilt = 0.0, last_x = m.x, off = Vector2.ZERO, ghost = null}


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and %Cookbook.visible and key.keycode in [KEY_LEFT, KEY_RIGHT]:
		get_viewport().set_input_as_handled()
		_show_book_page(_book_page + (1 if key.keycode == KEY_RIGHT else -1))
		return
	if key and key.pressed and not key.echo and key.keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		toggle_almanac()
		return
	if event is InputEventMouse:
		_mouse = (%Root as Control).make_input_local(event).position
	if _station_drag_input(event):
		return
	# After release the card is still flying to its spot (_drag kept until _drag_finish): mouse
	# motion then must not re-aim, or the arrow comes back and stays on screen.
	if _drag.is_empty() or _drag.get("released", false):
		return
	var m := _mouse
	if event is InputEventMouseMotion:
		_drag_move(m)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		get_viewport().set_input_as_handled()
		_drag_release(m)


## The card lifts out of the hand and stays there (bigger, straight); the targeting arrow does
## the aiming, from the card to whatever it would land on (art/focus_mockup steps 6–8).
func _drag_begin(_m: Vector2) -> void:
	var view: CardView = _drag.view
	var center := view.get_transform() * (view.size / 2.0)
	var ghost: CardView = CARD_VIEW.instantiate()
	%DragLayer.add_child(ghost)
	ghost.setup(view.card, true, false)
	ghost.pivot_offset = ghost.size / 2.0
	ghost.position = center - ghost.size / 2.0
	ghost.scale = view.scale
	ghost.rotation_degrees = view.rotation_degrees
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "scale", Vector2.ONE * view.base_scale * hold_scale, 0.14)
	_drag.ghost = ghost
	# Held a bit lower than the hover lift, so the card covers less of the stations.
	_drag.hold = center + Vector2(0, Pal.em(CardView.HOVER_LIFT_EM) * 0.5) if view.hovered else center
	_drag.lean = 0.0
	view.set_hovered(false)
	view.visible = false
	%Hand.modulate = hold_dim
	_drag.started = true
	_hide_tip()
	if view.card.def.is_ingredient():
		_highlight_stations(-1, view.card)


func _drag_move(m: Vector2) -> void:
	if not _drag.started:
		if m.distance_to(_drag.start) < DRAG_THRESHOLD:
			return
		_drag_begin(m)
	var ghost: CardView = _drag.ghost
	var hold: Vector2 = _drag.hold
	# The held card leans a little toward the cursor, so it feels attached to the arrow.
	_drag.lean += (clampf((m.x - hold.x) * 0.012, -7.0, 7.0) - _drag.lean) * 0.3
	# Eases into the hold pose, then leans a little toward the cursor.
	ghost.position = ghost.position.lerp(hold + (m - hold) * 0.04 - ghost.size / 2.0, 0.35)
	ghost.rotation_degrees = lerpf(ghost.rotation_degrees, _drag.lean, 0.35)
	var card: CardInstance = _drag.view.card
	var aim := _aim(m, card)
	_drag.aim = aim
	if card.def.is_ingredient():
		_highlight_stations(aim.station, card)
	var top := hold + Vector2(0, -ghost.size.y * _drag.view.base_scale * hold_scale * 0.5 + Pal.em(0.4))
	(%TargetArrow as TargetArrow).aim(top, aim.to, aim.mood, aim.text, aim.rect)


## What the held card would do if dropped at `m`: where the arrow points, its color and label,
## the bracketed target, and what _drag_release does (kind "station" | "enemy" | "player" | "").
func _aim(m: Vector2, card: CardInstance) -> Dictionary:
	var def := card.def
	var aim := {to = m, mood = TargetArrow.Mood.AIM, text = "", rect = Rect2(), kind = "", station = -1}
	var over := _station_at(m)
	if def.is_ingredient():
		if over >= 0:
			var r := _next_card_rect(over)
			aim.to = r.get_center()
			aim.rect = r
			aim.station = over
			var check := duel.can_play(card.uid, over)
			if not check.ok:
				aim.mood = TargetArrow.Mood.BAD
				aim.text = check.reason
				return aim
			aim.kind = "station"
			if duel.combo():
				# Live preview of what this card adds to the combo (GDD §4.5).
				var now := duel.combo_score()
				var then := duel.combo_score("player", card)
				aim.mood = TargetArrow.Mood.OK if then.dishes.size() > now.dishes.size() \
						or RecipeMatch.tail_accepts(duel.recipes, duel.stack(0), card) else TargetArrow.Mood.ALT
				aim.text = "%d × %s = %d  (+%d)" % [then.base, _mult_text(then.mult), then.hit, then.hit - now.hit]
				return aim
			var next: Array[CardInstance] = duel.stack(over).duplicate()
			next.append(card)
			var tk := RecipeMatch.ticket(duel.recipes, next)
			var recipe: RecipeDef = tk.recipe
			aim.mood = TargetArrow.Mood.OK
			match tk.state:
				"perfect":
					aim.text = "%s · Perfect!" % recipe.name
				"cooked":
					aim.text = "%s ready" % recipe.name
				"building":
					var done: int = tk.steps.filter(func(s: Dictionary) -> bool: return s.state == "done").size()
					aim.text = "%s %d/%d" % [recipe.name, done, tk.steps.size()]
				_:
					aim.mood = TargetArrow.Mood.ALT
					aim.text = "Off recipe"
		elif target_rect("enemy").has_point(m) or target_rect("player").has_point(m):
			aim.mood = TargetArrow.Mood.BAD
			aim.text = "Drop on a station"
		return aim
	var side := "enemy" if _hits_rival(def) else "player"
	var who := duel.enemy_def.name if side == "enemy" else "Apis"
	if over >= 0:
		aim.mood = TargetArrow.Mood.BAD
		aim.text = "Drop on %s" % who
	elif _in_play_zone(m) or target_rect(side).grow(Pal.em(1.0)).has_point(m):
		var r := target_rect(side)
		# The head lands on the portrait + bar; the brackets take the whole block.
		var core: Rect2 = (%RivalPortrait.get_global_rect().merge(%RivalHp.get_global_rect())) if side == "enemy" 				else %PlayerPortraitFrame.get_global_rect()
		aim.to = core.get_center()
		aim.rect = r
		aim.kind = side
		aim.mood = TargetArrow.Mood.OK
		aim.text = "%s: %s" % [who, def.text.replace("\n", " · ")]
	return aim


func _drag_release(m: Vector2) -> void:
	var d := _drag
	if not d.started:
		_drag = {}
		_toast("Drag a card to play it")
		return
	d.released = true
	(%TargetArrow as TargetArrow).clear()
	if not is_instance_valid(d.view) or not is_instance_valid(d.ghost):
		_drag_finish(-1, false, {})
		return
	var ghost: CardView = d.ghost
	var card: CardInstance = d.view.card
	var aim: Dictionary = d.get("aim", _aim(m, card))
	%Hand.modulate = Color.WHITE
	_busy = true
	var tw := create_tween().set_parallel()
	if aim.kind == "station":
		# Snap onto the station's next card spot; it lands with a squash in _station_column.
		var r: Rect2 = aim.rect
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(ghost, "position", r.get_center() - ghost.size / 2.0, drop_time)
		tw.tween_property(ghost, "scale", Vector2.ONE * (r.size.x / ghost.size.x), drop_time)
		tw.tween_property(ghost, "rotation_degrees", 0.0, drop_time)
		tw.chain().tween_callback(_drag_finish.bind(card.uid, true, aim))
	elif aim.kind != "":
		# Fly down the arrow into the rival (attacks, debuffs) or Apis (Composure, draw, Hype).
		var to: Vector2 = aim.to
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_property(ghost, "position", to - ghost.size / 2.0, drop_time * 1.6)
		tw.tween_property(ghost, "scale", Vector2.ONE * d.view.base_scale * 0.35, drop_time * 1.6)
		tw.tween_property(ghost, "rotation_degrees", 12.0 if to.x > d.hold.x else -12.0, drop_time * 1.6)
		tw.chain().tween_callback(_drag_finish.bind(card.uid, true, aim))
	else:
		var view: CardView = d.view
		var home := view.get_transform() * (view.size / 2.0)
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(ghost, "position", home - ghost.size / 2.0, 0.18)
		tw.tween_property(ghost, "scale", Vector2.ONE * view.base_scale, 0.18)
		tw.tween_property(ghost, "rotation_degrees", view.home_rot, 0.18)
		tw.chain().tween_callback(_drag_finish.bind(card.uid, false, aim))
		if aim.mood == TargetArrow.Mood.BAD and aim.text != "":
			_reject(aim.text)


func _drag_finish(uid: int, play: bool, aim: Dictionary) -> void:
	var d := _drag
	_drag = {}
	_busy = false
	(%TargetArrow as TargetArrow).clear()
	if is_instance_valid(d.get("ghost")):
		d.ghost.queue_free()
	if is_instance_valid(d.get("view")):
		d.view.visible = true
	%Hand.modulate = Color.WHITE
	_highlight_stations(-1)
	if not play:
		return
	_placed_uid = uid
	var r := duel.play(uid, aim.station)
	_report(r)
	if r.ok:
		_land(aim)


## The drop lands: a burst on the station's new top card (bigger and gold when it finishes a
## dish, orange off the recipe) or on the target block, plus a bump of what it hit.
func _land(aim: Dictionary) -> void:
	# The rebuilt station column is laid out on the next frame.
	await get_tree().process_frame
	var fxl: DropFx = %DropFx
	if aim.kind == "station" and duel.combo():
		var dishes: Array = duel.combo_score().dishes
		var last_dish_ends: bool = not dishes.is_empty() and dishes.back().to == duel.stack(0).size() - 1
		fxl.burst(_top_card_rect(0), Pal.GOLD if last_dish_ends else Pal.ORANGE, dish_ready_burst if last_dish_ends else 1.0)
		_bump(%ComboScore, 1.12 if last_dish_ends else 1.04)
		if last_dish_ends:
			var r: RecipeDef = dishes.back().recipe
			var rect := _top_card_rect(0)
			_float(Vector2(rect.get_center().x, rect.position.y - Pal.em(1.5)), "%s! +%d MULT" % [r.name.to_upper(), r.combo_mult()],
					Pal.GOLD, 1.5, "serve")
		return
	if aim.kind == "station":
		var i: int = aim.station
		var tk := duel.ticket(i)
		var rect := _top_card_rect(i)
		var ready_: bool = tk.state == "perfect" or tk.state == "cooked"
		var color := Pal.GOLD if tk.state != "improvised" else Pal.ORANGE
		fxl.burst(rect, color, dish_ready_burst if ready_ else 1.0)
		_bump(%Ticket1 if i == 0 else %Ticket2, 1.08)
		if ready_:
			var recipe: RecipeDef = tk.recipe
			_float(Vector2(rect.get_center().x, rect.position.y - Pal.em(1.5)), "%s READY!" % recipe.name.to_upper(),
					Pal.GOLD, 1.6, "serve")
			_bump(serve_button(i), 1.25)
		return
	var tr := target_rect(aim.kind)
	fxl.burst(tr, Pal.RED if aim.kind == "enemy" else Pal.GOLD, 1.2)
	_bump(%RivalPortrait if aim.kind == "enemy" else %PlayerPortraitFrame, 1.15)


## Quick scale pop around the center (ticket, bell, portrait).
func _bump(c: Control, amount: float) -> void:
	c.pivot_offset = c.size / 2.0
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * amount, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Drag the top card of a station onto another one (Duel.move_top). Returns true when the
## event was used. Runs in _input so it wins over the tooltip controls on the cards.
func _station_drag_input(event: InputEvent) -> bool:
	var m := _mouse
	var mb := event as InputEventMouseButton
	if _sdrag.is_empty():
		if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed or _locked() or not _drag.is_empty():
			return false
		# Cards on the Counter never move (GDD §4.2).
		if duel.combo():
			return false
		for i in duel.station_count():
			if _top_card_rect(i).has_point(m):
				get_viewport().set_input_as_handled()
				_sdrag = {from = i, start = m, started = false, ghost = null, off = Vector2.ZERO}
				return true
		return false
	if event is InputEventMouseMotion:
		if not _sdrag.started:
			if m.distance_to(_sdrag.start) < DRAG_THRESHOLD:
				return true
			if duel.moved_this_turn:
				_reject("Already moved a card this turn.")
				_sdrag = {}
				return true
			var r := _top_card_rect(_sdrag.from)
			var ghost := _stack_card(duel.stack(_sdrag.from).back(), true)
			%DragLayer.add_child(ghost)
			ghost.size = Vector2(Pal.em(CARD_W_EM), Pal.em(CARD_H_EM))
			ghost.scale = Vector2.ONE
			ghost.position = r.position
			ghost.rotation_degrees = 3.0
			_sdrag.off = m - r.position
			_sdrag.ghost = ghost
			_sdrag.started = true
			_hide_tip()
			var holder: Control = _cols[_sdrag.from].get_meta("holder")
			holder.get_child(-1).modulate.a = 0.25
		_sdrag.ghost.position = m - _sdrag.off
		var over := _station_at(m)
		for i in _cols.size():
			var on: bool = i == over and i != _sdrag.from
			var s := Ui.box(Color(Pal.BLUE, 0.25 if on else 0.0), Color(Pal.BLUE, 1.0 if on else 0.0), 0.2, 0.7, 0.0)
			_cols[i].add_theme_stylebox_override("panel", Ui.pad(s, 0.25, 0.25))
		return true
	if mb and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		get_viewport().set_input_as_handled()
		var d := _sdrag
		_sdrag = {}
		if is_instance_valid(d.ghost):
			d.ghost.queue_free()
		if d.started:
			var to := _station_at(m)
			if to >= 0 and to != d.from:
				_report(duel.move_top(d.from, to))
				return true
			_refresh()
		return true
	return false


func _in_play_zone(m: Vector2) -> bool:
	return m.y < %Root.size.y * PLAY_ZONE_FRAC


func _hits_rival(def: CardDef) -> bool:
	for e in def.effects:
		if e.kind == EffectDef.Kind.PRESSURE or (e.kind == EffectDef.Kind.STATUS and e.target == EffectDef.Target.ENEMY):
			return true
	return false


func _report(result: Dictionary) -> void:
	if not result.ok:
		_reject(result.reason)


func _reject(reason: String) -> void:
	_toast(reason)
	if reason.contains("Heat"):
		var orb: Control = %HeatFlame
		orb.pivot_offset = orb.size / 2.0
		var tw := create_tween()
		tw.tween_property(orb, "scale", Vector2.ONE * 1.2, 0.13)
		tw.parallel().tween_property(orb, "modulate", Color(1.6, 1.6, 1.6), 0.13)
		tw.tween_property(orb, "scale", Vector2.ONE, 0.3)
		tw.parallel().tween_property(orb, "modulate", Color.WHITE, 0.3)


# ================================================================ tooltips

func _tip(c: Control, title: String, text: String, icon_name: String) -> void:
	c.set_meta("tip", [title, text, icon_name])
	if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.mouse_default_cursor_shape = Control.CURSOR_HELP if not c is Button else Control.CURSOR_POINTING_HAND
	if not c.has_meta("tip_wired"):
		c.set_meta("tip_wired", true)
		c.mouse_entered.connect(_show_tip.bind(c))
		c.mouse_exited.connect(func() -> void: if _tip_owner == c: _hide_tip())


func _show_tip(c: Control) -> void:
	if not _drag.is_empty() or not c.has_meta("tip") or not is_instance_valid(c):
		return
	var t: Array = c.get_meta("tip")
	_tip_owner = c
	var tip: Control = %Tooltip
	for child in tip.get_children():
		child.queue_free()
	var box := Ui.tip_box(t[0], t[1], t[2])
	tip.add_child(box)
	tip.show()
	box.reset_size()
	var sz := box.get_combined_minimum_size()
	var r := c.get_global_rect()
	var area: Vector2 = %Root.size
	var below := r.position.y < area.y / 2.0
	var x := clampf(r.get_center().x - sz.x / 2.0, 8.0, area.x - sz.x - 8.0)
	var y := r.end.y + 8.0 if below else r.position.y - sz.y - 8.0
	tip.position = Vector2(x, y)


func _hide_tip() -> void:
	_tip_owner = null
	%Tooltip.hide()


# ================================================================ feedback

func _anchor(target: String) -> Vector2:
	if focus_mode:
		# No chefs: just under the rival block, just above the player portrait.
		var r := target_rect(target)
		return Vector2(r.get_center().x, r.end.y + Pal.em(2.5)) if target == "enemy" 				else Vector2(%PlayerPortraitFrame.get_global_rect().get_center().x, r.position.y - Pal.em(1.0))
	return anchors.rival if target == "enemy" else anchors.player


## The HUD block that stands for a side (targeting arrow, Focus Mode floats): the rival portrait,
## bar and info row, or the player portrait, bar, Composure and statuses.
func target_rect(side: String) -> Rect2:
	if side == "enemy":
		var r: Rect2 = %RivalPortrait.get_global_rect().merge(%RivalHp.get_global_rect())
		var info: Control = %Rival
		return r.merge(info.get_global_rect()) if info.visible and info.size.y > 0.0 else r
	return %PlayerPortraitFrame.get_global_rect().merge(%PlayerHp.get_global_rect()).merge(%IconShield.get_global_rect())


## Rival gimmicks (LEVEL_DESIGN.md §3): a callout, an emote, and a float over who it hits.
func _on_gimmick(kind: String, amount: int) -> void:
	var who := duel.enemy_def.name
	match kind:
		"showtime":
			_toast("SHOWTIME! %s's held dish hits +%d!" % [who, amount])
			_emote.pop("confident")
		"crowded":
			_toast("%s frowns at your crowded %s: Rattled!" % [who, "Counter" if duel.combo() else "Station"])
			_emote.pop("smug")
		"flare":
			_toast("Grill flare! Your next Serve is Burnt.")
			_emote.pop("angry")
		"phase2":
			var w := duel.rival_weakness()
			_toast("%s GETS SERIOUS!%s" % [who.to_upper(),
					"  Now weak to %s." % RecipeDef.cuisine_name(w) if w != "" else ""])
			_emote.pop("angry")
			if fx:
				fx.shake.add(0.6)
	_refresh()


func _toast(text: String) -> void:
	%ToastLabel.text = text
	var t: Control = %Toast
	t.show()
	t.reset_size()
	t.position = Vector2((%Root.size.x - t.size.x) / 2.0, %Root.size.y - Pal.em(11.5) - t.size.y)
	t.modulate.a = 0.0
	if _toast_tw and _toast_tw.is_valid():
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_property(t, "modulate:a", 1.0, 0.15)
	_toast_tw.tween_interval(1.25)
	_toast_tw.tween_callback(t.hide)


## Floating number over a chef (damage, block, status). Same timing as the CSS float-up.
## Mise en Place helped this side's opening hand (GRAND_DESIGN §4.2): shown, never hidden.
## Over Apis's stations, or over the rival's face-down stations (the swapped card stays secret).
func show_mise(side: String) -> void:
	var panel: Control = %RivalKitchen if side == "enemy" else %Board
	var at: Vector2 = panel.get_global_rect().get_center()
	_float(at + Vector2(0, -Pal.em(1.0)), "Mise en place!", Pal.GOLD, 1.3, "inspired", 0.1)


## Big hit number (FX_MASTERPLAN.md §5.6): slams in huge, holds, then drops. Grows with the hit.
func _slam_number(at: Vector2, text: String, amount: int) -> void:
	var size_em := lerpf(3.4, 5.2, clampf((amount - slam_number_at) / 25.0, 0.0, 1.0))
	var l := Ui.outlined(text, size_em, Pal.GOLD if amount >= slam_number_at * 2 else Pal.RED, 0.16)
	l.add_theme_color_override("font_shadow_color", Pal.HUD_INK)
	l.add_theme_constant_override("shadow_offset_x", roundi(Pal.em(0.3)))
	l.add_theme_constant_override("shadow_offset_y", roundi(Pal.em(0.3)))
	%Floaters.add_child(l)
	l.reset_size()
	l.pivot_offset = l.size / 2.0
	var p := at - l.size / 2.0 - Vector2(0, Pal.em(1.0))
	l.position = p
	l.rotation = deg_to_rad(randf_range(-6.0, 6.0))
	l.scale = Vector2.ONE * 2.4
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * 0.9, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.08)
	tw.tween_interval(0.55)
	tw.tween_property(l, "position", p + Vector2(0, Pal.em(2.5)), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


func _float(at: Vector2, text: String, color: Color, size_em: float, icon_name := "", delay := 0.0) -> void:
	var row := Ui.hbox(0.15)
	if icon_name != "":
		row.add_child(Ui.icon(icon_name, color, size_em * 0.9))
	row.add_child(Ui.outlined(text, size_em, color, 0.1))
	%Floaters.add_child(row)
	row.reset_size()
	row.pivot_offset = row.size / 2.0
	var p := at + Vector2(randf_range(-20.0, 20.0), 0.0) - row.size / 2.0
	row.position = p + Vector2(0, Pal.em(0.4) * size_em)
	row.scale = Vector2.ONE * 0.6
	row.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(row, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(row, "scale", Vector2.ONE * 1.15, 0.16)
	tw.parallel().tween_property(row, "position", p, 0.16)
	tw.tween_property(row, "scale", Vector2.ONE, 0.11)
	tw.tween_property(row, "position", p - Vector2(0, Pal.em(2.2) * size_em), 0.83).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(row, "modulate:a", 0.0, 0.83).set_ease(Tween.EASE_IN)
	tw.tween_callback(row.queue_free)


## Dish reveal over the served station: Apis's station, or the rival's face-down stations
## (the rival's dish is revealed only now, as it hits; GRAND_DESIGN §1.3).
func _show_dish(side: String, recipe: RecipeDef, perfect: bool, signature: bool, burnt: bool) -> void:
	var rival := side == "enemy"
	if rival:
		%DishKicker.text = ("%s SERVES" % duel.enemy_def.name.to_upper()) if recipe else "%s IMPROVISES" % duel.enemy_def.name.to_upper()
	else:
		%DishKicker.text = "DISH SERVED" if recipe else "NO RECIPE MATCHED"
	%DishName.text = recipe.name if recipe else "Improvised Dish"
	for c in %DishTags.get_children():
		c.queue_free()
	var combo_serve := not rival and duel.combo()
	if combo_serve:
		# Combo Stack: every dish on the Counter, the formula is the headline (GDD §4.5).
		var sc := _last_combo
		var names := PackedStringArray()
		for dd: Dictionary in sc.get("dishes", []):
			names.append(dd.recipe.name)
		%DishKicker.text = "COMBO SERVED" if not names.is_empty() else "NO DISH, JUST INGREDIENTS"
		%DishName.text = " + ".join(names) if not names.is_empty() else "%d ingredients" % sc.get("cards", 0)
		%DishTags.add_child(_dish_tag("serve", "%d × %s = %d" % [sc.get("base", 0), _mult_text(sc.get("mult", 1.0)), sc.get("damage", 0)],
				Pal.GOLD, Pal.INK))
		if sc.get("cuisine", 0) != 0:
			%DishTags.add_child(_dish_tag("", "%s %+d" % ["Weakness" if sc.cuisine > 0 else "Their specialty", sc.cuisine],
					Pal.GREEN if sc.cuisine > 0 else Pal.HUD_EMPTY, Pal.CREAM))
		if sc.get("links", []).size() > 0:
			%DishTags.add_child(_dish_tag("", "%d Link" % sc.links.size(), Color(1, 1, 1, 0.13), Pal.CREAM))
		if sc.get("chains", 0) > 0:
			%DishTags.add_child(_dish_tag("", "Chain x%s" % _mult_text(pow(Duel.CHAIN_MULT, sc.chains)), Pal.ORANGE, Pal.INK))
	if perfect and not combo_serve:
		%DishTags.add_child(_dish_tag("check", "Perfect Order x%s" % Duel.PERFECT_ORDER_MULT, Pal.GOLD, Pal.INK))
	if signature:
		%DishTags.add_child(_dish_tag("crown", "Signature x2", Pal.GOLD, Pal.INK))
	if burnt:
		%DishTags.add_child(_dish_tag("burnt", "Burnt -50%", Pal.RED, Color.WHITE))
	if recipe and not perfect and not combo_serve:
		%DishTags.add_child(_dish_tag("", "Out of order", Color(1, 1, 1, 0.13), Pal.CREAM))
	match duel.cuisine_reaction(recipe, side) if recipe and not combo_serve else "":
		"weak":
			%DishTags.add_child(_dish_tag("", "Weakness +%d" % duel.weakness_bonus, Pal.GREEN, Pal.CREAM))
		"home":
			%DishTags.add_child(_dish_tag("", "Their specialty -%d" % duel.specialty_penalty, Pal.HUD_EMPTY, Pal.CREAM))
		"known":
			%DishTags.add_child(_dish_tag("", "Known -%d" % duel.specialty_penalty, Pal.PURPLE, Pal.CREAM))
	%DishTags.visible = %DishTags.get_child_count() > 0
	%DishName.text = %DishName.text.to_upper()
	# Serve frame (duel_moments.html 2): the box pops in and fades. A Counter Serve has just been shown card
	# by card, so it only leaves a short note over the rival's tray and the table stays lit.
	var b: Control = %DishBanner
	var box: Control = %Box
	b.show()
	b.modulate.a = 0.0
	box.pivot_offset = box.size / 2.0
	box.scale = Vector2.ONE * 0.6
	%DishDim.visible = not combo_serve
	box.position.y = banner_combo_y if combo_serve else banner_y
	if _banner_tw and _banner_tw.is_valid():
		_banner_tw.kill()
	_banner_tw = create_tween()
	_banner_tw.tween_property(b, "modulate:a", 1.0, 0.18)
	_banner_tw.parallel().tween_property(box, "scale", Vector2.ONE * 1.06, 0.2)
	_banner_tw.tween_property(box, "scale", Vector2.ONE, 0.12)
	_banner_tw.tween_interval(0.9 if combo_serve else 1.25)
	_banner_tw.tween_property(b, "modulate:a", 0.0, 0.28)
	_banner_tw.tween_callback(b.hide)


## A canvas pill (pill(): gold, brass or grey) holding a short line in caps.
func _dish_tag(_icon_name: String, text: String, bg: Color, _fg: Color) -> Control:
	var kind := "grey"
	var fg := Color("#f0e2c8")
	if bg == Pal.GOLD:
		kind = "gold"
		fg = Color("#2f2724")
	elif bg == Pal.ORANGE or bg == Pal.GREEN:
		kind = "brass"
		fg = Color("#2f2724")
	elif bg == Pal.RED:
		kind = "brass"
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxTexture.new()
	sb.texture = load("res://assets/ui/duel/pill_%s.png" % kind)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_texture_margin(side, 3.0)
	sb.set_content_margin_all(6.0)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	return p


## Signature Dish cut-in (duel_moments.html 3): the dimmed table, gold rays, the ink bar with Apis
## cropped at 4x on the left, SIGNATURE DISH, the dish name slammed in, the bonus pills, letterbox.
## Apis only: the Signature Dish is the MC's move (GDD §4.5). Played by FxDirector / SignatureCutscene.
## Runs on real time, so it keeps moving while a cutscene freezes the world.
func play_cutin(dish: String) -> void:
	%CutInDish.text = dish.to_upper()
	for c in %CutInPills.get_children():
		c.queue_free()
	%CutInPills.add_child(_dish_tag("", "×2 Damage", Pal.GOLD, Pal.INK))
	%CutInPills.add_child(_dish_tag("", "+%d Hype" % 50, Pal.ORANGE, Pal.INK))
	var chef: ChefPortrait = %CutInChef
	chef.whole = true
	chef.pixel_size = 12
	chef.show_look(ChefLook.named("apis"), "full")
	chef.size = Vector2(ChibiArt.SIZE) * 12
	# drawChibi(116, 260, apis, 4) inside the clip that starts at grid y 40.
	chef.position = Vector2(116 * 3 - ChibiArt.FEET.x * 12, (260 - 40) * 3 - ChibiArt.FEET.y * 12)
	var c: Control = %CutIn
	c.show()
	c.modulate.a = 1.0
	var area: Vector2 = %Root.size
	(%CutInRays.material as ShaderMaterial).set_shader_parameter("aspect", area.x / area.y)
	var bar: Control = %CutInBar
	bar.position = Vector2(-area.x * 1.2, 0)
	if _cutin_tw and _cutin_tw.is_valid():
		_cutin_tw.kill()
	_cutin_tw = create_tween().set_ignore_time_scale(true)
	_cutin_tw.tween_method(func(v: float) -> void:
		(%CutInRays.material as ShaderMaterial).set_shader_parameter("spin", v), 0.0, 25.0, 1.6)
	_cutin_tw.parallel().tween_property(bar, "position", Vector2.ZERO, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cutin_tw.parallel().tween_property(c, "modulate:a", 0.0, 0.32).set_delay(1.28)
	_cutin_tw.tween_callback(c.hide)


## Fade the cut-in out early (a cutscene cuts to its close-up). Real time.
func end_cutin(time := 0.15) -> void:
	var c: Control = %CutIn
	if not c.visible:
		return
	if _cutin_tw and _cutin_tw.is_valid():
		_cutin_tw.kill()
	_cutin_tw = create_tween().set_ignore_time_scale(true)
	_cutin_tw.tween_property(c, "modulate:a", 0.0, time)
	_cutin_tw.tween_callback(c.hide)


func _pop_in(box: Control) -> void:
	Pop.open(box)


# ================================================================ Recipe Book

## Chapter ribbons out of the right edge of the book (duel_moments.html 1), one per cookbook; the
## open chapter sticks out further. Art: book_ribbon_<id>[_on].png at grid (520, 70 + 30 i).
func _build_ribbons() -> void:
	for c in %BookRibbons.get_children():
		c.queue_free()
	var seen: PackedStringArray = []
	for i in _book_recipes.size():
		var id := _book_recipes[i].book
		if id in seen:
			continue
		seen.append(id)
		var first := i
		var b := TextureButton.new()
		b.set_meta("book", id)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.position = Vector2(520, 70 + (seen.size() - 1) * 30) * 3.0
		b.size = Vector2(90, 24) * 3.0
		b.pressed.connect(func() -> void: _show_book_page(first))
		var l := Label.new()
		l.text = id.to_upper()
		l.add_theme_font_size_override("font_size", 15)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		%BookRibbons.add_child(b)


## Cookbook right page: step boxes start at this grid y and end above the effect text (BookEffect
## sits at grid y 232).
const BOOK_STEPS_TOP := 94
const BOOK_STEPS_BOTTOM := 228


## One recipe per spread (duel_moments.html 1): the dish piled on the plate, its name, cuisine and
## pills on the left page; the cooking order, the effect and the order note on the right.
func _show_book_page(i: int) -> void:
	if _book_recipes.is_empty():
		return
	_book_page = wrapi(i, 0, _book_recipes.size())
	var r := _book_recipes[_book_page]
	%BookNote.text = "%s COOKBOOK" % r.book.to_upper()
	%PageNum.text = "%d / %d" % [_book_page + 1, _book_recipes.size()]
	%PageDishName.text = r.name.to_upper()
	%PageDishName.k = 3 if PixelText.text_w(r.name) * 3 <= 190 else 2
	%PageDishName.position.y = (204 if %PageDishName.k == 3 else 207) * 3.0
	%PageDishBook.text = "%d STEPS · %s" % [r.requires.size(), RecipeDef.cuisine_name(r.cuisine).to_upper()]
	for c in %DishPills.get_children():
		c.queue_free()
	if duel:
		match duel.cuisine_reaction(r, "player"):
			"weak":
				%DishPills.add_child(_dish_tag("", "Weak spot +%d" % duel.weakness_bonus, Pal.GREEN, Pal.INK))
			"home":
				%DishPills.add_child(_dish_tag("", "Their home -%d" % duel.specialty_penalty, Pal.HUD_EMPTY, Pal.CREAM))
			"known":
				%DishPills.add_child(_dish_tag("", "Known -%d" % duel.specialty_penalty, Pal.RED, Pal.CREAM))
	for c in %PageDishArt.get_children():
		c.queue_free()
	_dish_art(r)
	for c in %BookSteps.get_children():
		c.queue_free()
	var n := r.requires.size()
	for k in n:
		_book_step(r.requires[k], k, k < n - 1, n)
	%BookEffect.text = r.text.to_upper()
	%PerfectNote.text = "ONLY THIS EXACT ORDER"
	%PerfectNote2.text = "IN ONE ROW MAKES THE DISH"
	for b in %BookRibbons.get_children():
		var on: bool = b.get_meta("book") == r.book
		var id: String = b.get_meta("book")
		var path := "res://assets/ui/duel/book_ribbon_%s%s.png" % [id, "_on" if on else ""]
		b.texture_normal = load(path) if ResourceLoader.exists(path) else load("res://assets/ui/duel/book_ribbon_basics%s.png" % ("_on" if on else ""))
		var l: Label = b.get_child(0)
		var w := 84 if on else 74
		l.position = Vector2(w - 6 - PixelText.text_w(l.text), 7) * 3.0
		l.add_theme_color_override("font_color", Color("#f0e2c8") if on else Color("#dcbf9c"))


## Left-page dish: the recipe's ingredients piled on the plate (grid centre x 220, plate at y 168),
## first step at the bottom.
func _dish_art(r: RecipeDef) -> void:
	var y := 168.0 - 84.0 - 14.0
	for k in r.requires.size():
		var tag := _req_tag(r.requires[k])
		var em := 4.2 if k == 0 else 3.4
		var ic := Ui.icon(r.requires[k], Pal.tag_color(tag), em)
		var px := Pal.em(em)
		ic.size = Vector2.ONE * px
		ic.position = Vector2(100 * 3.0 - px / 2.0, y * 3.0 - px / 2.0)
		%PageDishArt.add_child(ic)
		y -= 22.0


## Right-page step k (duel_moments.html 1): a paper box with a tone square and the icon, "ANY FAT" /
## the key ingredient, "STEP n", and an arrow down to the next. Long recipes (4-5 steps) get shorter
## boxes so the last one ends above the effect text (BOOK_STEPS_BOTTOM).
func _book_step(req: String, k: int, arrow: bool, n: int = 3) -> void:
	var tag := _req_tag(req)
	var key := req.begins_with("card:")
	var tone := Pal.tag_color(tag)
	var pitch := mini(42, int((BOOK_STEPS_BOTTOM - BOOK_STEPS_TOP) / float(n)))
	var h := mini(30, pitch - 4)
	var y := BOOK_STEPS_TOP + k * pitch
	var sq := h - 8
	var g := 3.0
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(334, y) * g
	box.size = Vector2(172, h + 4) * g
	box.draw.connect(func() -> void:
		_sbox(box, 0, 0, 172, h, tone.darkened(0.35), 2)
		_sbox(box, 0, 0, 172, h - 1, Color("#fff4dc") if key else Color("#f0e2c8"), 2)
		box.draw_rect(Rect2(Vector2(2, 0) * g, Vector2(168, 1) * g), Color("#fff4dc"))
		_sbox(box, 4, 4, sq, sq, tone, 1)
		if arrow:
			var rows := clampi(pitch - h - 1, 1, 5)
			for j in rows:
				var half := rows - 1 - j
				box.draw_rect(Rect2(Vector2(86 - half, h + 1 + j) * g, Vector2(2 * half + 1, 1) * g), Color("#6e5848")))
	%BookSteps.add_child(box)
	var em := 1.6 * sq / 22.0
	var ic := Ui.icon(req if key else tag, Color.WHITE if Ui.is_pixel_icon(tag) else Pal.CREAM, em)
	ic.size = Vector2.ONE * Pal.em(em)
	ic.position = Vector2(4 + sq / 2.0, 4 + sq / 2.0) * g - ic.size / 2.0
	box.add_child(ic)
	for line in [[_req_name(req).to_upper() if key else "ANY " + _req_name(req).to_upper(), h / 2.0 - 7.0, Color("#2f2724")],
			["STEP %d" % (k + 1), h / 2.0 + 2.0, Color("#6e5848")]]:
		var l := Label.new()
		l.text = line[0]
		l.position = Vector2(sq + 12, line[1] - 2) * g
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", line[2])
		box.add_child(l)


## Canvas S(): a filled box with stepped corners of r grid px, drawn on c (3 stage px per grid px).
func _sbox(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color, r: int) -> void:
	var g := 3.0
	for j in r:
		var inset := r - j
		c.draw_rect(Rect2(Vector2(x + inset, y + j) * g, Vector2(w - 2 * inset, 1) * g), col)
		c.draw_rect(Rect2(Vector2(x + inset, y + h - 1 - j) * g, Vector2(w - 2 * inset, 1) * g), col)
	c.draw_rect(Rect2(Vector2(x, y + r) * g, Vector2(w, h - 2 * r) * g), col)


# ================================================================ Chef's Flow (GRAND_DESIGN §5)

## Seconds after a Serve before the pick overlay opens (the dish reveal plays first).
const FLOW_PICK_DELAY := 1.2
## Pixel chip size in the HUD modifier row.
const FLOW_BADGE_EM := 2.2


## "FLOW ●●○" toward the next modifier, then one chip per modifier owned (tooltip = what it does).
func _fill_flow(box: HBoxContainer, side: String) -> void:
	for c in box.get_children():
		c.queue_free()
	var k := duel.kitchen(side)
	var meter := Ui.hbox(0.2)
	meter.add_child(Ui.icon("quality", Pal.GOLD, 0.95))
	for i in k.flow_threshold():
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2.ONE * Pal.em(0.7)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.add_theme_stylebox_override("panel", Ui.box(Pal.GOLD if i < k.flow else Pal.PAPER, Pal.INK, 0.1, 1.0, 0.0))
		meter.add_child(pip)
	_tip(meter, "Chef's Flow %d/%d" % [k.flow, k.flow_threshold()],
			"Every dish you Serve fills 1. Full: pick 1 of 3 modifiers for the rest of the duel.", "check")
	box.add_child(meter)
	for id: String in k.modifiers:
		var m := GameDB.modifier(id)
		var n: int = k.modifiers[id]
		var chip := _modifier_badge(m, n, FLOW_BADGE_EM)
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.set_meta("modifier", id)
		_tip(chip, m.name + (" x%d" % n if n > 1 else ""), m.describe(n), m.icon)
		box.add_child(chip)


## A modifier's pixel chip + emblem (scenes/ui/modifier_badge.tscn), `size_em` square.
func _modifier_badge(m: ModifierDef, stacks: int, size_em: float) -> ModifierBadge:
	var b: ModifierBadge = MODIFIER_BADGE.instantiate()
	b.custom_minimum_size = Vector2.ONE * Pal.em(size_em)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.setup(m, stacks)
	return b


func _on_flow_offer(side: String, choices: Array[ModifierDef]) -> void:
	if side != "player":
		return
	var d := duel
	await get_tree().create_timer(FLOW_PICK_DELAY).timeout
	# Still this duel's open offer (not restarted, not already picked).
	if d != duel or d.kitchen("player").offer != choices:
		return
	show_flow_pick(choices)


## The pick-1-of-3 overlay (FlowPick in duel_ui.tscn). Input is locked until a card is picked.
func show_flow_pick(choices: Array[ModifierDef]) -> void:
	_hide_tip()
	for c in %FlowChoices.get_children():
		c.queue_free()
	var k := duel.kitchen("player")
	# duel_moments.html 4: cards at grid x 106 / 252 / 398, y 104 (the art starts 4 px left of the card).
	var xs := [106, 252, 398]
	for j in choices.size():
		var card := _flow_card(choices[j], k.mod(choices[j].id))
		%FlowChoices.add_child(card)
		card.place(Vector2(xs[j % 3] - 4, 104) * 3.0)
	%FlowPick.show()
	_pop_in(%FlowBox)
	var i := 0
	for card: Control in %FlowChoices.get_children():
		card.pivot_offset = card.size / 2.0
		card.scale = Vector2.ONE * 0.7
		card.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(card, "scale", Vector2.ONE, 0.25).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "modulate:a", 1.0, 0.15).set_delay(0.08 * i)
		i += 1


## One pick card (scenes/ui/flow_pick_card.tscn, drawn on pick_card.png).
func _flow_card(m: ModifierDef, owned: int) -> FlowPickCard:
	var card: FlowPickCard = FLOW_PICK_CARD.instantiate()
	card.setup(m, owned)
	card.pressed.connect(_pick_flow.bind(m.id))
	return card


func _pick_flow(id: String) -> void:
	if duel == null or not %FlowPick.visible:
		return
	if not duel.pick_modifier(id).ok:
		return
	for card: FlowPickCard in %FlowChoices.get_children():
		_fly_pick(card, card.modifier.id == id)
	%FlowPick.hide()
	_refresh()


## The picked modifier shrinks into its chip beside Apis; the other cards drop away. The pick itself is
## already over, so nothing waits for this.
func _fly_pick(card: FlowPickCard, chosen: bool) -> void:
	card.let_go()
	card.reparent(%Floaters)
	card.pivot_offset = card.size / 2.0
	var tw := card.create_tween()
	if not chosen:
		tw.tween_property(card, "position:y", card.position.y + 700.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(card, "rotation", 0.35 * (1.0 if card.position.x > 800.0 else -1.0), 0.4)
		tw.parallel().tween_property(card, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(card.queue_free)
		return
	var id := card.modifier.id
	var row: Control = %PlayerFlow
	var to := row.get_global_rect().position + Vector2(row.size.x, row.size.y / 2.0) - card.size / 2.0
	tw.tween_property(card, "scale", Vector2.ONE * 1.1, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "global_position", to, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(card, "scale", Vector2.ONE * 0.08, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		card.queue_free()
		for chip in row.get_children():
			if chip.get_meta("modifier", "") == id and not chip.is_queued_for_deletion():
				_bump(chip, 1.6))


## A modifier was taken: Apis's floats up from the HUD; the rival's is announced by the
## Turn Director (TONY GOT / HOT PAN!) and floats over the rival.
func _on_modifier_gained(side: String, m: ModifierDef, stacks: int) -> void:
	var label := m.name + (" x%d" % stacks if stacks > 1 else "")
	var at: Vector2 = _anchor(side)
	_float(at + Vector2(0, -Pal.em(1.0)), label, Pal.GOLD, 1.3, m.icon, 0.1 if side == "player" else 0.9)


# ================================================================ Almanac (GRAND_DESIGN §6)

## Almanac button / Tab: open (pauses the game) or close. On the rival's turn it waits for
## the player's turn instead of stopping the rival halfway through.
func toggle_almanac() -> void:
	if %Almanac.visible:
		%Almanac.close()
		return
	if almanac_keeper == null:
		return
	if _almanac_blocked():
		_almanac_queued = not _almanac_queued
		if _almanac_queued:
			_toast("The Almanac opens on your turn.")
		return
	open_almanac()


func open_almanac() -> void:
	_almanac_queued = false
	_hide_tip()
	if _hover:
		_hover.set_hovered(false)
		_hover = null
	%Almanac.open(almanac_keeper.almanac)


## Only on a calm moment: the Recipe Book, the result screen, or the player's own turn with
## nothing animating or being dragged.
func _almanac_blocked() -> bool:
	if %Cookbook.visible or duel == null:
		return false
	if _announcer.visible or (director and director.running):
		return true
	if duel.over():
		return false
	return duel.phase != "player" or _busy or not _drag.is_empty() or not _sdrag.is_empty()


## Red dot on the Almanac button while something new is waiting in it.
func _refresh_almanac_dot() -> void:
	%AlmanacDot.visible = almanac_keeper != null and not almanac_keeper.almanac.unseen.is_empty()
