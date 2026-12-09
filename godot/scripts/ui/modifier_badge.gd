class_name ModifierBadge
extends Control
## A Chef's Flow modifier drawn as pixel art: the Common or Rare chip, the modifier's emblem in
## the chip's hole, and the stack count in the bottom-right socket (GRAND_DESIGN §5).
## The art children of %Art are placed in chip pixels and %Art is scaled to this control's size,
## so the layout can be tuned in modifier_badge.tscn. Set custom_minimum_size from the caller.

const EMBLEM_PATH := "res://assets/pixel/modifiers/%s.png"

@export var chip_common: Texture2D
@export var chip_rare: Texture2D
## Side of the chip art in pixels; %Art is scaled from this to the control size.
@export var chip_px := 45.0
## Center of the stack socket in chip pixels.
@export var socket_center := Vector2(38.0, 37.5)
## Stack number height in chip pixels (it may spill over the socket so it stays readable).
@export var stack_font_px := 11.0
## Smallest stack number in screen pixels, for small HUD chips.
@export var stack_font_min := 14
@export var stack_color := Color("fff4dc")
## Off: emblem only (e.g. sitting on the pick card's plate); the stack number stays.
@export var show_chip := true

var _stacks := 1


func _ready() -> void:
	resized.connect(_layout)
	_layout()


## Show modifier `m` with `stacks` stacks (the number shows from 2 up).
func setup(m: ModifierDef, stacks := 1) -> void:
	_stacks = stacks
	%Chip.texture = chip_rare if m.is_rare() else chip_common
	var path := EMBLEM_PATH % m.id
	if ResourceLoader.exists(path):
		%Emblem.texture = load(path)
		%Emblem.self_modulate = Color.WHITE
	else:  # no pixel emblem yet: fall back to the tinted UI icon
		%Emblem.texture = Ui.icon_tex(m.icon)
		%Emblem.self_modulate = Pal.GOLD if m.is_rare() else Pal.ORANGE
	_layout()


func _layout() -> void:
	if not is_node_ready():
		return
	var s := minf(size.x, size.y) / chip_px
	%Art.scale = Vector2.ONE * s
	%Chip.visible = show_chip
	%Art.position = (size - Vector2.ONE * chip_px * s) / 2.0
	var stack: Label = %Stack
	stack.visible = _stacks > 1
	stack.text = str(_stacks)
	var font := maxi(stack_font_min, roundi(stack_font_px * s))
	stack.add_theme_font_size_override("font_size", font)
	stack.add_theme_color_override("font_color", stack_color)
	stack.add_theme_color_override("font_outline_color", Pal.INK)
	stack.add_theme_constant_override("outline_size", maxi(4, roundi(font * 0.3)))
	Ui.pixel_shadow(stack, Pal.INK, font)
	var box := Vector2.ONE * font * 1.4
	stack.size = box
	stack.position = %Art.position + socket_center * s - box / 2.0
