class_name CardView
extends Control
## One card in hand. Layout lives in card_view.tscn; this fills it from a CardInstance and
## owns the card's own motion (fan pose, hover lift, deal-in, shake). DuelUI does the drag.

## Canvas card (art/canvas/cards.html, direction B "Burst"): each face is one pixel image drawn
## at 1 grid px per texel (art/canvas/export_cards.mjs), shown at 2x here; the hand scales it 1.5x
## (= 3x, the HUD grid), the picker 3x. Nearest filtering keeps every pixel square.
const FACE_DIR := "res://assets/ui/cards/%s.png"
## Hover lift: 22 HUD grid px (duel_hud.html, the lifted Tomato).
const HOVER_LIFT_EM := 3.94

## Hover grows the card by this much on top of base_scale, so its text reads at a glance.
@export_range(1.0, 1.8, 0.01) var hover_scale := 1.0

var card: CardInstance
var playable := true
## Size of the card in hand (DuelUI.hand_card_scale). The scene is drawn at 1x; keyword tips
## are counter-scaled so they stay normal size.
var base_scale := 1.0
var _tips_left := false
## Fan pose set by DuelUI.layout_hand().
var home_pos := Vector2.ZERO
var home_rot := 0.0
## Fan y without the arc lift; hover lifts from here.
var base_y := 0.0
var hovered := false
## Showing the card back (see set_face_down()).
var face_down := false

var _tween: Tween


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	%Hint.add_theme_stylebox_override("normal", Ui.pad(Ui.box(Pal.GOLD, Pal.HUD_INK, 0.12, 0.0, 0.0), 0.35, 0.05))
	%Hint.add_theme_color_override("font_color", Pal.HUD_INK)
	%Hint.text = ""


## Recipe hint (GDD §4.5): a gold step number over the card ("1" = play this next). "" hides it.
func set_hint(text: String) -> void:
	%Hint.visible = text != "" and not face_down
	%Hint.text = text
	%Hint.custom_minimum_size.x = 40.0
	%Hint.reset_size()
	%Hint.position.x = (size.x - %Hint.size.x) / 2.0


func setup(card_: CardInstance, playable_: bool, tips_left: bool) -> void:
	card = card_
	playable = playable_
	var d := card.def
	var path := FACE_DIR % d.id
	%Face.texture = load(path) if ResourceLoader.exists(path) else load(FACE_DIR % "back")
	_show_face()

	# Keyword tips beside the card (left side for cards right of center).
	for child in %Tips.get_children():
		child.queue_free()
	%Tips.add_child(_tip(Keywords.card_role(d)))
	for k in Keywords.for_card(d):
		%Tips.add_child(_tip(k))
	_tips_left = tips_left
	set_base_scale(base_scale)

	modulate = Color.WHITE if playable else Color(0.86, 0.83, 0.8)

func _tip(k: Dictionary) -> Control:
	return Ui.tip_box(k.name, k.text, k.icon)


## Card size in hand. Tips keep their normal size, beside the scaled card.
func set_base_scale(s: float) -> void:
	base_scale = s
	scale = Vector2.ONE * s
	%Tips.scale = Vector2.ONE / s
	%Tips.position.x = -Pal.em(Ui.TIP_W_EM + 0.6) / s if _tips_left else size.x + Pal.em(0.6) / s


## Where the card is drawn in its fan pose, ignoring rotation (hover hit-tests, tests).
func visual_rect() -> Rect2:
	return Rect2(home_pos + pivot_offset * (1.0 - base_scale), size * base_scale)


## Fan pose whose drawn top-left corner is `top_left` (the pivot sits below the card).
func pose_at(top_left: Vector2) -> Vector2:
	return top_left - pivot_offset * (1.0 - base_scale)


## Snap or glide to the fan pose.
func go_home(animated := true) -> void:
	_kill()
	var target_pos := home_pos
	var target_rot := home_rot
	var target_scale := Vector2.ONE * base_scale
	if hovered:
		target_pos.y = base_y - Pal.em(HOVER_LIFT_EM)
		target_rot = 0.0
		target_scale = Vector2.ONE * base_scale * hover_scale
	if not animated:
		position = target_pos
		rotation_degrees = target_rot
		scale = target_scale
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", target_pos, 0.16)
	_tween.tween_property(self, "rotation_degrees", target_rot, 0.16)
	_tween.tween_property(self, "scale", target_scale, 0.16)


## Hovering lifts the card out of the fan and shows its keyword tips.
func set_hovered(on: bool) -> void:
	if hovered == on:
		return
	hovered = on
	%Tips.visible = on
	z_index = 60 if on else get_index()
	go_home()


## New card flies in from the draw pile side, staggered by `delay`.
func deal_in(delay: float) -> void:
	_kill()
	position = home_pos + Vector2(Pal.em(-18), Pal.em(4))
	rotation_degrees = home_rot - 25.0
	modulate.a = 0.0
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", home_pos, 0.32).set_delay(delay)
	_tween.tween_property(self, "rotation_degrees", home_rot, 0.32).set_delay(delay)
	_tween.tween_property(self, "modulate:a", 1.0, 0.2).set_delay(delay)


## Show the card back (the %Back panel) instead of the face. The opening hand waits face down
## through the 3 · 2 · 1 countdown.
func set_face_down(on: bool) -> void:
	face_down = on
	%Hint.visible = %Hint.text != "" and not on
	_show_face()
	# A back never hints whether the card is playable.
	modulate = Color.WHITE if on or playable else Color(0.86, 0.83, 0.8)


## The back (face_down) or the face.
func _show_face() -> void:
	%Back.visible = face_down
	%Face.visible = not face_down


## Turn over to the face: squash to an edge, swap sides, pop back with a small lift.
func flip_up(delay: float, duration := 0.32) -> void:
	_kill()
	var half := duration / 2.0
	var full := Vector2.ONE * base_scale
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_property(self, "position:y", home_pos.y - Pal.em(1.6), half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, "scale", Vector2(0.0, base_scale * 1.06), half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(set_face_down.bind(false))
	_tween.tween_property(self, "scale", full, half).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, "position:y", home_pos.y, half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Rejected (can't play): quick sideways shake.
func shake() -> void:
	_kill()
	var x := position.x
	_tween = create_tween()
	for dx in [-0.4, 0.4, -0.2, 0.0]:
		_tween.tween_property(self, "position:x", x + Pal.em(dx), 0.065)


func _kill() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
