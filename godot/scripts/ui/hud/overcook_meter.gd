@tool
class_name OvercookMeter
extends Control
## Layout D Overcook meter (UI_REDESIGN mockup, COMBO_STACK §3): a vertical column of `cap`
## segments, gold → orange → red, the caption on top and "N / cap" under it. `preview` blinks the
## segments the dragged card would add; `fire` makes the whole column flicker red.

@export var cap := 12:
	set(v):
		cap = maxi(1, v)
		queue_redraw()
@export var value := 0:
	set(v):
		value = v
		queue_redraw()
@export var preview := 0:
	set(v):
		preview = v
		queue_redraw()
@export var fire := false:
	set(v):
		fire = v
		queue_redraw()
@export var bar_width := 40.0
@export var gap := 3.0
@export var font_size := 18
@export var caption := "Overcook"

const GOLD := Color("#f2b632")
const ORANGE := Color("#e07b28")
const RED := Color("#d8342c")
const EMPTY := Color("#3a2c25")
const RIM := Color("#0e0907")
const CREAM := Color("#f6ead2")
const MUTED := Color("#b5a693")
const OK := Color("#5fd068")

var _t := 0.0


func _process(delta: float) -> void:
	if fire or preview > 0:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var cap_h := font_size + 8.0
	var foot_h := font_size + 8.0
	var x := (size.x - bar_width) / 2.0
	var y0 := cap_h
	var h := size.y - cap_h - foot_h
	var sh := (h - gap * (cap - 1)) / cap
	# The pixel font is wide: step the caption down (whole 5 px font steps) until it fits, then center it,
	# letting it spill past the narrow meter rather than cutting it.
	var cs := font_size
	while cs > 10 and font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x > size.x:
		cs -= 5
	var cw := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x
	draw_string(font, Vector2((size.x - cw) / 2.0, font_size), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, MUTED)
	for i in cap:
		var y := y0 + h - (i + 1) * sh - i * gap
		var r := Rect2(x, y, bar_width, sh)
		var col := _color(i)
		var on := i < value
		var fill := col if on else EMPTY
		if fire and on:
			fill = RED if int(_t * 10.0) % 2 == 1 else Color("#ff8a3a")
		draw_rect(r, fill)
		if preview > 0 and i >= value and i < value + preview:
			var a := 0.55 + 0.45 * sin(_t * 12.0)
			draw_rect(r, Color(col, a))
			draw_rect(r, CREAM, false, 3.0)
		else:
			draw_rect(r, RIM, false, 2.0)
	var shown := value + preview
	var c := Color("#ff7a66") if shown >= cap else (OK if preview > 0 else CREAM)
	# Centered by hand like the caption: a width limit would cut "0 / 12" down to "0 / 1".
	var count := "%d / %d" % [mini(shown, 99), cap]
	var nw := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - nw) / 2.0, size.y - 6.0), count, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)


## Segment color: the lower ~60 % gold, then orange, the top one red.
func _color(i: int) -> Color:
	if i >= cap - 1:
		return RED
	if i >= roundi(cap * 0.58):
		return ORANGE
	return GOLD
