class_name FlowPickCard
extends Button
## One card of the Chef's Flow pick-1-of-3 overlay, drawn on pick_card.png: the modifier's
## emblem sits on the plate, COMMON / RARE on the ribbon, name and text in the box below.
## Regions are in card-art pixels and the art is drawn at a whole-number scale so it stays crisp.

## Screen pixels per card-art pixel.
@export var pixel_scale := 5
## Screen pixels per emblem pixel (the emblem has its own pixel grid).
@export var emblem_scale := 3
@export var art_px := Vector2(46, 68)
## Center of the plate, where the emblem goes.
@export var plate_center := Vector2(23.5, 16.5)
## Ribbon text area.
@export var ribbon_rect := Rect2(14, 31, 19, 4)
## Text box (inside its ink border).
@export var box_rect := Rect2(8, 43, 31, 19)
## How much the card grows on hover.
@export var hover_scale := 1.05

var modifier: ModifierDef


func _ready() -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	_layout()


## Show modifier `m`; `owned` = stacks the player already has (picking adds one).
func setup(m: ModifierDef, owned: int) -> void:
	modifier = m
	name = "Pick_" + m.id
	%Badge.setup(m)  # the stack goes in StackLine below, not on the plate
	%Rarity.text = "RARE" if m.is_rare() else "COMMON"
	%Rarity.add_theme_color_override("font_color", Pal.GOLD.darkened(0.5) if m.is_rare() else Pal.INK_SOFT)
	%ModName.text = m.name
	%ModText.text = m.describe(owned + 1)
	%StackLine.visible = owned > 0
	%StackLine.text = "Stack %d → %d" % [owned, owned + 1]
	_layout()


func _layout() -> void:
	if not is_node_ready():
		return
	var s := float(pixel_scale)
	custom_minimum_size = art_px * s
	size = custom_minimum_size
	pivot_offset = size / 2.0
	%Art.size = art_px * s
	var badge: Control = %Badge
	badge.custom_minimum_size = Vector2.ONE * 45.0 * emblem_scale
	badge.size = badge.custom_minimum_size
	# Put the emblem (centered on (22, 21.5) of the 45-px badge) on the plate.
	badge.position = plate_center * s - Vector2(22.0, 21.5) * emblem_scale
	_place(%Rarity, ribbon_rect, s)
	# Autowrap labels need their width up front, or the box grows to fit one word per line.
	for l: Label in [%ModName, %ModText, %StackLine]:
		l.custom_minimum_size.x = box_rect.size.x * s
	_place(%TextBox, box_rect, s)
	# The wrapped text's height is only known after a frame; size the box again then.
	%TextBox.set_deferred("size", box_rect.size * s)
	%Rarity.add_theme_font_size_override("font_size", roundi(Pal.em(0.7)))
	%ModName.add_theme_font_size_override("font_size", roundi(Pal.em(1.1)))
	%ModText.add_theme_font_size_override("font_size", roundi(Pal.em(0.8)))
	%StackLine.add_theme_font_size_override("font_size", roundi(Pal.em(0.75)))


func _place(c: Control, r: Rect2, s: float) -> void:
	c.position = r.position * s
	c.size = r.size * s


func _hover(on: bool) -> void:
	create_tween().tween_property(self, "scale", Vector2.ONE * (hover_scale if on else 1.0), 0.08)
