class_name ButtonJuice
extends Node
## Every button in the game pops a little when the pointer reaches it and squashes when pressed (a node
## in main.tscn, like the click sound in Audio: buttons built later are found too). Grows by pixels, not
## by percent, so a wide card does not jump further than a small button, and it always settles back at
## scale 1 so pixel text stays sharp. A button with its own motion opts out: set_meta("no_juice", true).

## How many pixels bigger / smaller the longest side gets.
@export var hover_px := 14.0
@export var press_px := 22.0
@export var hover_time := 0.2
@export var press_time := 0.22


func _ready() -> void:
	get_tree().node_added.connect(_hook)
	for b in get_tree().root.find_children("*", "BaseButton", true, false):
		_hook(b)


func _hook(n: Node) -> void:
	var b := n as BaseButton
	if b == null or b.has_meta("juiced") or b is FlowPickCard:
		return
	b.set_meta("juiced", true)
	b.mouse_entered.connect(func() -> void: _pop(b, hover_px, hover_time))
	b.button_down.connect(func() -> void: _pop(b, -press_px, press_time))


func _pop(b: BaseButton, px: float, time: float) -> void:
	if b.disabled or b.has_meta("no_juice") or not b.is_visible_in_tree():
		return
	var old: Tween = b.get_meta("juice_tween") if b.has_meta("juice_tween") else null
	if old and old.is_valid():
		old.kill()
	b.pivot_offset = b.size / 2.0
	var tw := b.create_tween()
	b.set_meta("juice_tween", tw)
	tw.tween_property(b, "scale", Vector2.ONE * (1.0 + px / maxf(60.0, maxf(b.size.x, b.size.y))), time * 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE, time * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
