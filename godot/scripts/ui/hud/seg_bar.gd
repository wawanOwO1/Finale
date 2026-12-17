@tool
class_name SegBar
extends Control
## Segmented gauge (Hype in the top bar, stats on cards): N squares on an ink strip.
## Full = last segment white and the frame turns purple.

@export var segments := 10:
	set(v):
		segments = maxi(1, v)
		queue_redraw()
@export var max_value := 100.0
@export var value := 0.0:
	set(v):
		value = v
		queue_redraw()
@export var full := false:
	set(v):
		full = v
		queue_redraw()
@export var fill_color := Color("#f2b632")
@export var partial_color := Color("#e07b28")
@export var empty_color := Color("#4a382c")
@export var frame_color := Color("#1a120d")
@export var full_frame_color := Color("#8a3fb0")
@export var pad := 4.0
@export var gap := 4.0
@export_group("Sprite skin")
## The Pass skin (art/the_pass): frame sprite over the whole bar, one segment sprite per filled
## slot inside the trough (a partly filled slot is cropped).
@export var frame_texture: Texture2D:
	set(v):
		frame_texture = v
		queue_redraw()
@export var segment_texture: Texture2D:
	set(v):
		segment_texture = v
		queue_redraw()
## Trough inside the frame sprite, as fractions of the bar size: left, top, right, bottom.
@export var trough := Vector4(0.015, 0.16, 0.015, 0.17)

## Seconds slide_to() takes (0 = jump).
@export var slide_time := 0.35

var _goal := -1.0
var _slide: Tween


## Fill or drain to `v` smoothly. Returns true when the value is new.
func slide_to(v: float) -> bool:
	if is_equal_approx(v, _goal):
		return false
	var first := _goal < 0.0
	_goal = v
	if _slide and _slide.is_valid():
		_slide.kill()
	if first or slide_time <= 0.0 or not is_inside_tree():
		value = v
		return not first
	_slide = create_tween()
	_slide.tween_property(self, "value", v, slide_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return true


func _draw() -> void:
	if frame_texture:
		_draw_skinned()
		return
	draw_rect(Rect2(Vector2.ZERO, size), full_frame_color if full else frame_color)
	var seg_w := (size.x - pad * 2.0 - gap * (segments - 1)) / segments
	var per := max_value / segments
	var h := size.y - pad * 2.0
	for i in segments:
		var r := Rect2(pad + i * (seg_w + gap), pad, seg_w, h)
		draw_rect(r, empty_color)
		draw_rect(Rect2(r.position, Vector2(r.size.x, maxf(1.0, h * 0.15))), empty_color.lightened(0.1))
		var amount := clampf((value - i * per) / per, 0.0, 1.0)
		if amount <= 0.0:
			continue
		var c := fill_color if amount >= 1.0 else partial_color
		if full and i == segments - 1:
			c = Color.WHITE
		var f := Rect2(r.position, Vector2(r.size.x * amount, r.size.y))
		draw_rect(f, c)
		draw_rect(Rect2(f.position, Vector2(f.size.x, maxf(1.0, h * 0.2))), c.lightened(0.3))


func _draw_skinned() -> void:
	draw_texture_rect(frame_texture, Rect2(Vector2.ZERO, size), false)
	var inner := Rect2(size * Vector2(trough.x, trough.y), size * Vector2(1.0 - trough.x - trough.z, 1.0 - trough.y - trough.w))
	var seg_w := (inner.size.x - gap * (segments - 1)) / segments
	var per := max_value / segments
	for i in segments:
		var amount := clampf((value - i * per) / per, 0.0, 1.0)
		if amount <= 0.0:
			continue
		var r := Rect2(inner.position + Vector2(i * (seg_w + gap), 0), Vector2(seg_w * amount, inner.size.y))
		var tint := Color.WHITE if amount >= 1.0 else Color(1, 0.8, 0.7)
		if full and i == segments - 1:
			tint = Color(1.6, 1.6, 1.6)
		if segment_texture:
			var ts := segment_texture.get_size()
			draw_texture_rect_region(segment_texture, r, Rect2(Vector2.ZERO, Vector2(ts.x * amount, ts.y)), tint)
		else:
			draw_rect(r, fill_color)
