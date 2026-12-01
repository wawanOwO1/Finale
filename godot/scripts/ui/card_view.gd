class_name CardView
extends Control
## One card in hand. Layout lives in card_view.tscn; this fills it from a CardInstance and
## owns the card's own motion (fan pose, hover lift, deal-in, shake). DuelUI does the drag.

## Card v2 (canvas board "Kartu v2"): cream rim (gold for Signature), dark body, teal cost block,
## name banner, art window tinted per type, Quality bar on ingredients.
const TECH_ART := Color("#2f6f7a")
const SIG_ART := Color("#4a2a3a")
## Art window contents: flat tag icon vs. a card's own pixel-art picture (CardDef.art).
const ART_ICON_PX := 46.0
const ART_PICTURE_PX := 58.0
const HOVER_LIFT_EM := 4.4
## Hover grows the card by this much on top of base_scale.
const HOVER_SCALE := 1.1

## Pixel card back (62x86, tools/make_back_template.gd + compose_card.gd). Empty = the flat
## teal panel back.
@export var back_sprite: Texture2D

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
## The card has a full sprite (CardDef.card_sprite) and draws it instead of the flat panels.
var _sprite_mode := false

var _tween: Tween
var _glow: Tween


func _ready() -> void:
	if back_sprite:
		%Back.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		$Back/BackInner.visible = false
		$Back/BackIcon.visible = false
		%BackSprite.texture = back_sprite
		%BackSprite.visible = true


func setup(card_: CardInstance, playable_: bool, tips_left: bool) -> void:
	card = card_
	playable = playable_
	var d := card.def
	var sig := d.special == "signature"
	var tag := "technique" if not d.is_ingredient() else d.first_tag()
	%CostLabel.text = str(d.cost)
	%Name.text = d.name
	%Type.text = "Signature" if sig else ("Ingredient · %s" % tag if d.is_ingredient() else "Technique")
	%Text.text = "[center]%s[/center]" % Keywords.highlight(d.text)

	var body: StyleBoxFlat = %Body.get_theme_stylebox("panel").duplicate()
	body.bg_color = Pal.CARD_RIM_RARE if sig else Pal.CARD_RIM
	%Body.add_theme_stylebox_override("panel", body)
	var banner: StyleBoxFlat = %Banner.get_theme_stylebox("panel").duplicate()
	banner.bg_color = Pal.GOLD if sig else Pal.CARD_BANNER
	%Banner.add_theme_stylebox_override("panel", banner)

	var art: StyleBoxFlat = %Art.get_theme_stylebox("panel").duplicate()
	art.bg_color = SIG_ART if sig else (Pal.tag_color(tag).darkened(0.55) if d.is_ingredient() else TECH_ART)
	%Art.add_theme_stylebox_override("panel", art)
	if d.art:
		# Full-color pixel art: no tint, and a bit bigger than the flat tag icons.
		%ArtIcon.texture = d.art
		%ArtIcon.self_modulate = Color.WHITE
		%ArtIcon.custom_minimum_size = Vector2.ONE * ART_PICTURE_PX
	else:
		%ArtIcon.texture = Ui.icon_tex("crown" if sig else tag)
		%ArtIcon.self_modulate = Pal.GOLD if sig else (Pal.tag_color(tag).lightened(0.15) if d.is_ingredient() else Pal.CREAM)
		%ArtIcon.custom_minimum_size = Vector2.ONE * ART_ICON_PX
	%QualityBar.visible = d.is_ingredient()
	%QualityBar.value = d.quality

	# Full card sprite (frame + illustration): the same texts go on top of it instead.
	_sprite_mode = d.card_sprite != null
	%Sprite.texture = d.card_sprite
	%SpriteCost.text = %CostLabel.text
	%SpriteName.text = d.name
	%SpriteType.text = %Type.text
	%SpriteText.text = %Text.text
	%SpriteQuality.visible = d.is_ingredient()
	%SpriteQuality.value = d.quality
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
	if sig:
		_start_glow(body)


func _tip(k: Dictionary) -> Control:
	return Ui.tip_box(k.name, k.text, k.icon)


## Card size in hand. Tips keep their normal size, beside the scaled card.
func set_base_scale(s: float) -> void:
	base_scale = s
	scale = Vector2.ONE * s
	%Tips.scale = Vector2.ONE / s
	%Tips.position.x = -Pal.em(13.0 + 0.6) / s if _tips_left else size.x + Pal.em(0.6) / s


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
		target_scale = Vector2.ONE * base_scale * HOVER_SCALE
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
	_show_face()
	# A back never hints whether the card is playable.
	modulate = Color.WHITE if on or playable else Color(0.86, 0.83, 0.8)


## Back, sprite face or the flat-panel face, depending on face_down and CardDef.card_sprite.
func _show_face() -> void:
	var panels := not face_down and not _sprite_mode
	var sprite := not face_down and _sprite_mode
	%Back.visible = face_down
	%Body.visible = panels
	$Inner.visible = panels
	$Content.visible = panels
	%Sprite.visible = sprite
	%SpriteFace.visible = sprite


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


func _start_glow(body: StyleBoxFlat) -> void:
	if _sprite_mode:
		# The panel shadow is hidden under a sprite: pulse the sprite's own warmth instead.
		_glow = create_tween().set_loops()
		_glow.tween_property(%Sprite, "self_modulate", Color(1.18, 1.05, 0.85), 0.8)
		_glow.tween_property(%Sprite, "self_modulate", Color.WHITE, 0.8)
		return
	body.shadow_size = 8
	_glow = create_tween().set_loops()
	_glow.tween_property(body, "shadow_color", Color("#ff7a1a"), 0.8)
	_glow.tween_property(body, "shadow_color", Color("#ffb43a"), 0.8)
