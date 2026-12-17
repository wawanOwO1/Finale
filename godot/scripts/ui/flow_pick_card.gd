class_name FlowPickCard
extends Button
## One card of the Chef's Flow pick-1-of-3 overlay (duel_moments.html 4 modCard): teal frame (purple
## when rare) with a paper face, the modifier's emblem on the plate, COMMON / RARE on the ribbon, the
## name in big pixel caps, its text and the stack line. The art is mod_common / mod_rare.png at 3x
## (one canvas grid px = 3 stage px); the card itself starts 4 grid px in (texture x 4).

const G := 3.0
## Plate centre in the texture (grid px).
const PLATE := Vector2(72, 47)
## Stage px per emblem px: 6 fills the plate (2 left the emblem a speck on it, 15 Dec).
@export var emblem_scale := 6
## Lift on hover (grid px), like the hovered card on the page.
@export var hover_lift := 8.0
## The hover halo (mod_glow.png) breathes: lowest alpha, and speed (radians per second).
@export var glow_min := 0.65
@export var glow_speed := 5.0

var modifier: ModifierDef
var _rest_y := 0.0
var _gone := false
var _t := 0.0


func _ready() -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	set_process(false)


## Show modifier `m`; `owned` = stacks the player already has (picking adds one).
func setup(m: ModifierDef, owned: int) -> void:
	modifier = m
	name = "Pick_" + m.id
	%Art.texture = load("res://assets/ui/duel/mod_%s.png" % ("rare" if m.is_rare() else "common"))
	%Badge.setup(m)  # the stack goes in StackLine below, not on the plate
	var badge: Control = %Badge
	badge.custom_minimum_size = Vector2.ONE * 45.0 * emblem_scale
	badge.size = badge.custom_minimum_size
	badge.position = PLATE * G - Vector2(22.0, 21.5) * emblem_scale
	# COMMON / RARE is drawn on the ribbon in mod_common / mod_rare.png.
	%Rarity.visible = false
	# The name in k 2 caps (cflatBig); a name wider than the card face goes on two lines.
	var words := m.name.to_upper().split(" ")
	var two := PixelText.text_w(m.name.to_upper()) * 2 > 128 and words.size() > 1
	var cut := words.size() / 2
	%ModName.text = " ".join(words.slice(0, cut)) if two else m.name.to_upper()
	%ModName2.text = " ".join(words.slice(cut))
	%ModName2.visible = two
	%ModName.position.y = (100 if two else 106) * G
	%ModText.position.y = (132 if two else 126) * G
	%ModText.text = m.describe(owned + 1).to_upper()
	%StackLine.text = "STACK %d TO %d" % [owned, owned + 1] if owned > 0 else "NEW"
	%StackLine.add_theme_color_override("font_color", Color("#6e5848") if owned > 0 else Color("#76352f"))


## Where the card rests (stage px); hover lifts it from here.
func place(at: Vector2) -> void:
	position = at
	_rest_y = at.y



## The pick is made: no more hover, bob or clicks, so the caller can fly the card away.
func let_go() -> void:
	_gone = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	%Glow.visible = false
	%Bob.hold = true
	set_process(false)


func _hover(on: bool) -> void:
	if _gone:
		return
	%Glow.visible = on
	# The idle bob (Bob, an IdleBob) parks while the card is lifted; the halo breathes meanwhile.
	%Bob.hold = on
	_t = 0.0
	set_process(on)
	create_tween().tween_property(self, "position:y", _rest_y - (hover_lift * G if on else 0.0), 0.08)


func _process(delta: float) -> void:
	_t += delta
	%Glow.modulate.a = lerpf(glow_min, 1.0, 0.5 + 0.5 * cos(_t * glow_speed))
