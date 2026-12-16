@tool
class_name HpBar
extends Control
## Confidence bar (HUD v2): ink frame, dark track, flat fill with a light top edge, a blue
## Composure cap on the right when shield > 0, and "now/max" text in the middle.

## The real value. The drawn bar runs after it: the fill drops fast and a pale trail drains behind it;
## a heal fills up behind a green preview. snap() skips that (a new duel).
@export_range(0.0, 1.0) var ratio := 1.0:
	set(v):
		v = clampf(v, 0.0, 1.0)
		if v < ratio:
			_trail_wait = trail_wait
			_jolt = 1.0
		ratio = v
		if Engine.is_editor_hint() or not is_inside_tree():
			snap()
		else:
			set_process(true)
		queue_redraw()
@export var shield := 0:
	set(v):
		shield = maxi(0, v)
		queue_redraw()
@export var text := "60/60":
	set(v):
		text = v
		queue_redraw()
@export var fill_color := Color("#d8342c")
@export var shield_color := Color("#3f7fae")
@export var track_color := Color("#120c09")
@export var frame_color := Color("#1a120d")
@export var inner_line := Color("#3b2c22")
@export var border := 4.0
@export var font_size := 24
@export var text_color := Color("#fbf3e2")
## Crack overlay after a big hit (FX_MASTERPLAN.md §3.2): 0 = none, 1 = fully drawn. FxDirector
## sets it to 1 and fades it out. crack_seed picks where the cracks run.
@export_range(0.0, 1.0) var crack := 0.0:
	set(v):
		crack = clampf(v, 0.0, 1.0)
		queue_redraw()
var crack_seed := 0

@export_group("Motion")
@export var trail_color := Color("#f6d7a0")
@export var heal_color := Color("#8fbf6a")
## Seconds the trail waits after the last hit before it drains.
@export_range(0.0, 1.0, 0.01) var trail_wait := 0.28
## Share of the bar the trail drains per second.
@export_range(0.1, 4.0, 0.05) var trail_speed := 0.9
## Sideways jolt on a loss (px).
@export var jolt_px := 6.0
@export_group("")

var _shown := 1.0
var _trail := 1.0
var _trail_wait := 0.0
var _jolt := 0.0


func _ready() -> void:
	snap()


## Draw the real value at once.
func snap() -> void:
	_shown = ratio
	_trail = ratio
	_jolt = 0.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	_shown = move_toward(_shown, ratio, delta * (6.0 if ratio < _shown else 0.7))
	_jolt = move_toward(_jolt, 0.0, delta * 5.0)
	_trail_wait -= delta
	if _trail < _shown:
		_trail = _shown
	elif _trail_wait <= 0.0:
		_trail = move_toward(_trail, _shown, delta * trail_speed)
	queue_redraw()
	if _shown == ratio and _trail == ratio and _jolt == 0.0:
		set_process(false)


@export_group("Sprite skin")
## The Pass skin (art/the_pass): when set, the frame sprite is drawn over the whole bar and the
## fill sprite is cropped to `ratio` inside the trough. Colors above are then only for text/cracks.
@export var frame_texture: Texture2D:
	set(v):
		frame_texture = v
		queue_redraw()
@export var fill_texture: Texture2D:
	set(v):
		fill_texture = v
		queue_redraw()
## Trough inside the frame sprite, as fractions of the bar size: left, top, right, bottom.
@export var trough := Vector4(0.05, 0.175, 0.03, 0.125)
## Draw the blue Composure cap inside the bar (off when a shield icon beside the bar shows it).
@export var shield_cap := true


func _draw() -> void:
	if _jolt > 0.0:
		draw_set_transform(Vector2(roundf(sin(_jolt * 18.0) * _jolt * jolt_px), 0.0))
	if frame_texture:
		_draw_skinned()
		return
	var b := border
	draw_rect(Rect2(Vector2.ZERO, size), frame_color)
	var inner := Rect2(Vector2.ONE * b, size - Vector2.ONE * b * 2.0)
	draw_rect(inner, track_color)
	draw_rect(inner, inner_line, false, 2.0)
	var font := get_theme_default_font()
	var cap_w := 0.0
	if shield > 0:
		cap_w = maxf(size.y * 1.1, font.get_string_size(str(shield), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(font_size * 0.8)).x + 14.0)
	var full := inner.size.x - cap_w
	var w := full * _shown
	_draw_motion(inner, full)
	if w > 0.0:
		var f := Rect2(inner.position + Vector2(2, 2), Vector2(maxf(0.0, w - 4.0), inner.size.y - 4.0))
		draw_rect(f, fill_color)
		draw_rect(Rect2(f.position, Vector2(f.size.x, f.size.y * 0.25)), fill_color.lightened(0.25))
		draw_rect(Rect2(f.position + Vector2(0, f.size.y * 0.78), Vector2(f.size.x, f.size.y * 0.22)), fill_color.darkened(0.25))
	if cap_w > 0.0:
		var c := Rect2(Vector2(inner.end.x - cap_w, inner.position.y), Vector2(cap_w, inner.size.y))
		draw_rect(c, shield_color)
		draw_rect(Rect2(c.position, Vector2(c.size.x, c.size.y * 0.25)), shield_color.lightened(0.3))
		draw_rect(Rect2(c.position, Vector2(b * 0.75, c.size.y)), frame_color)
		_text(c, str(shield), roundi(font_size * 0.8))
	if crack > 0.0:
		_cracks(inner)
	_text(Rect2(inner.position, Vector2(inner.size.x - cap_w, inner.size.y)), text, font_size)


func _draw_skinned() -> void:
	var inner := Rect2(size * Vector2(trough.x, trough.y), size * Vector2(1.0 - trough.x - trough.z, 1.0 - trough.y - trough.w))
	var font := get_theme_default_font()
	var cap_w := 0.0
	if shield_cap and shield > 0:
		cap_w = maxf(inner.size.y * 1.4, font.get_string_size(str(shield), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(font_size * 0.8)).x + 10.0)
	draw_texture_rect(frame_texture, Rect2(Vector2.ZERO, size), false)
	var full := inner.size.x - cap_w
	var w := full * _shown
	_draw_motion(inner, full)
	if w > 0.0 and fill_texture:
		var ts := fill_texture.get_size()
		draw_texture_rect_region(fill_texture, Rect2(inner.position, Vector2(w, inner.size.y)), Rect2(Vector2.ZERO, Vector2(ts.x * w / inner.size.x, ts.y)))
	elif w > 0.0:
		draw_rect(Rect2(inner.position, Vector2(w, inner.size.y)), fill_color)
	if cap_w > 0.0:
		var c := Rect2(Vector2(inner.end.x - cap_w, inner.position.y), Vector2(cap_w, inner.size.y))
		draw_rect(c, shield_color)
		draw_rect(Rect2(c.position, Vector2(c.size.x, c.size.y * 0.25)), shield_color.lightened(0.3))
		_text(c, str(shield), roundi(font_size * 0.8))
	if crack > 0.0:
		_cracks(inner)
	_text(Rect2(inner.position, Vector2(inner.size.x - cap_w, inner.size.y)), text, font_size)


## Behind the fill: the pale trail of a loss, the green preview of a heal.
func _draw_motion(inner: Rect2, full: float) -> void:
	if _trail > _shown:
		draw_rect(Rect2(inner.position, Vector2(full * _trail, inner.size.y)), trail_color)
	elif ratio > _shown:
		draw_rect(Rect2(inner.position, Vector2(full * ratio, inner.size.y)), heal_color)


## Two jagged ink lines top to bottom, with a light edge, on a 2 px step so they read as pixel art.
func _cracks(r: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = crack_seed
	var ink := Color(frame_color, crack)
	var light := Color(fill_color.lightened(0.5), crack * 0.8)
	for n in 2:
		var x := r.position.x + r.size.x * rng.randf_range(0.2 + n * 0.4, 0.4 + n * 0.4)
		var pts := PackedVector2Array()
		var steps := 4
		for i in steps + 1:
			var y := r.position.y + r.size.y * i / steps
			pts.append(Vector2(snappedf(x + rng.randf_range(-9.0, 9.0), 2.0), snappedf(y, 2.0)))
		draw_polyline(pts, light, 2.0)
		for i in pts.size():
			pts[i] += Vector2(2, 0)
		draw_polyline(pts, ink, 3.0)


func _text(r: Rect2, s: String, fs: int) -> void:
	var font := get_theme_default_font()
	var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2(r.position.x + (r.size.x - tw) / 2.0, r.position.y + r.size.y / 2.0 + (font.get_ascent(fs) - font.get_descent(fs)) / 2.0)
	draw_string(font, p + Vector2(2, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, frame_color)
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_color)
