class_name TargetArrow
extends Control
## Targeting arrow while a card is held (art/focus_mockup steps 6–8): a curved trail of pixel
## chevrons from the card to the cursor, or snapped onto the target, with a head, corner
## brackets around the target and a short label ("Omelette 2/3", "Drop on a station").
## A node in duel_ui.tscn (%TargetArrow); DuelUI calls aim() / clear(). Looks are tuned here.

enum Mood { AIM, OK, ALT, BAD }

@export_group("Shape")
## Distance between chevrons along the curve, px.
@export var chevron_spacing := 42.0
## Chevron half-height at the head end, px (they grow from 70% at the card).
@export var chevron_size := 16.0
## Arrow head half-height, px.
@export var head_size := 34.0
## How far the curve bows out, as a fraction of its length.
@export_range(0.0, 0.6, 0.01) var bend := 0.25
## Chevrons crawl toward the target at this speed, px/s.
@export var flow_speed := 110.0
## Ink outline width, px.
@export var outline := 4.0
## Seconds the head takes to glide onto a new target (snaps feel magnetic, not instant).
@export_range(0.0, 0.3, 0.01) var snap_time := 0.07
@export_group("Colors")
## No target under the cursor yet.
@export var color_aim := Color("#fbf3e2")
## Valid target (continues a recipe, hits the rival).
@export var color_ok := Color("#f2b632")
## Valid but off the recipe path (improvised dish).
@export var color_alt := Color("#e07b28")
## Not allowed here.
@export var color_bad := Color("#d8342c")
@export var ink := Color("#1a120d")
@export_group("Brackets")
## Corner bracket arm length, px.
@export var bracket_len := 26.0
@export var bracket_width := 6.0
## Brackets breathe in and out by this much, px.
@export var bracket_pulse := 5.0
@export_group("Label")
@export var label_font_size := 26
@export var label_pad := Vector2(14, 6)

var from := Vector2.ZERO
var to := Vector2.ZERO
var mood := Mood.AIM
var text := ""
var target_rect := Rect2()
var _head := Vector2.ZERO
var _t := 0.0
## 1 → 0 when a new target is locked: the brackets pop in from bigger.
var _pop := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


## Point the arrow from `from_` to `to_`. `rect` = the target to bracket (empty = none).
func aim(from_: Vector2, to_: Vector2, mood_: Mood, text_ := "", rect := Rect2()) -> void:
	if not visible:
		_head = to_
		_t = 0.0
		show()
	if rect.has_area() and (not target_rect.has_area() or rect != target_rect):
		_pop = 1.0
	from = from_
	to = to_
	mood = mood_
	text = text_
	target_rect = rect
	queue_redraw()


func clear() -> void:
	target_rect = Rect2()
	text = ""
	hide()


func color() -> Color:
	match mood:
		Mood.OK:
			return color_ok
		Mood.ALT:
			return color_alt
		Mood.BAD:
			return color_bad
	return color_aim


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_pop = maxf(0.0, _pop - delta * 6.0)
	# Glides onto a target; with no target it sticks to the cursor.
	var k := 1.0 if snap_time <= 0.0 or not target_rect.has_area() else 1.0 - exp(-delta / snap_time)
	_head = _head.lerp(to, k)
	queue_redraw()


func _draw() -> void:
	var c := color()
	var pts := _curve(from, _head, 40)
	var lens: PackedFloat32Array = [0.0]
	for i in range(1, pts.size()):
		lens.append(lens[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total := lens[lens.size() - 1]
	if total < 8.0:
		return
	if target_rect.has_area():
		_draw_brackets(target_rect, c)
	# Chevrons crawl from the card toward the head; none under the head itself.
	var stop := total - head_size * 1.1
	var s := fmod(_t * flow_speed, chevron_spacing)
	while s < stop:
		var u := s / maxf(1.0, stop)
		var at := _sample(pts, lens, s)
		var alpha := clampf(s / 30.0, 0.0, 1.0)
		_draw_shape(_chevron(), at[0], at[1], chevron_size / 15.0 * lerpf(0.7, 1.0, u), c, alpha)
		s += chevron_spacing
	var end := _sample(pts, lens, total)
	var back := _sample(pts, lens, maxf(0.0, total - 12.0))
	_draw_shape(_head_shape(), end[0], (end[0] - back[0]).angle(), head_size / 38.0, c, 1.0)
	if text != "":
		_draw_label(c)


## Quadratic curve that leaves the card going up, then bends toward the target.
func _curve(a: Vector2, b: Vector2, n: int) -> PackedVector2Array:
	var mid := (a + b) / 2.0
	var d := b - a
	var side := 1.0 if d.x >= 0.0 else -1.0
	var ctrl := mid + Vector2(-d.y, d.x).normalized() * d.length() * bend * side
	ctrl.y = minf(ctrl.y, mid.y)
	var out := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		out.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	return out


## [position, angle] at arc length `s`.
func _sample(pts: PackedVector2Array, lens: PackedFloat32Array, s: float) -> Array:
	for i in range(1, pts.size()):
		if lens[i] >= s:
			var seg := lens[i] - lens[i - 1]
			var f := 0.0 if seg <= 0.0 else (s - lens[i - 1]) / seg
			return [pts[i - 1].lerp(pts[i], f), (pts[i] - pts[i - 1]).angle()]
	var n := pts.size()
	return [pts[n - 1], (pts[n - 1] - pts[n - 2]).angle()]


## Chevron pointing +x, half-height 15.
func _chevron() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-17, -15), Vector2(7, -15), Vector2(20, 0), Vector2(7, 15), Vector2(-17, 15), Vector2(-4, 0)])


## Head pointing +x with its tip at the origin, half-height 38.
func _head_shape() -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, 0), Vector2(-54, -38), Vector2(-42, 0), Vector2(-54, 38)])


func _draw_shape(shape: PackedVector2Array, at: Vector2, angle: float, scale_: float, c: Color, alpha: float) -> void:
	var xf := Transform2D(angle, Vector2.ONE * scale_, 0.0, at)
	var p := xf * shape
	var closed := p.duplicate()
	closed.append(p[0])
	# Ink outline first (thick), then the fill, then a thin light edge on top for a pixel bevel.
	draw_polyline(closed, Color(ink, alpha), outline * 2.0, false)
	draw_colored_polygon(p, Color(c, alpha))
	draw_polyline(closed, Color(c.lightened(0.35), alpha * 0.8), 1.5, false)


func _draw_brackets(r: Rect2, c: Color) -> void:
	var grow := bracket_pulse * (0.5 + 0.5 * sin(_t * 7.0)) + _pop * 22.0
	r = r.grow(grow + 6.0)
	var l := bracket_len
	var corners := [
		[r.position, Vector2(1, 0), Vector2(0, 1)],
		[Vector2(r.end.x, r.position.y), Vector2(-1, 0), Vector2(0, 1)],
		[Vector2(r.position.x, r.end.y), Vector2(1, 0), Vector2(0, -1)],
		[r.end, Vector2(-1, 0), Vector2(0, -1)],
	]
	var a := 1.0 - _pop * 0.6
	for pass_ in 2:
		var w := bracket_width + (outline * 2.0 if pass_ == 0 else 0.0)
		var col := Color(ink, a) if pass_ == 0 else Color(c, a)
		for k in corners:
			var p: Vector2 = k[0]
			draw_polyline(PackedVector2Array([p + k[1] * l, p, p + k[2] * l]), col, w, false)


func _draw_label(c: Color) -> void:
	var font := get_theme_default_font()
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_font_size)
	var box := Vector2(size.x, label_font_size * 1.1) + label_pad * 2.0
	var at: Vector2
	if target_rect.has_area():
		# Above the target, or below it when there is no room above.
		at = Vector2(target_rect.get_center().x - box.x / 2.0, target_rect.position.y - box.y - 22.0)
		if at.y < 8.0:
			at.y = target_rect.end.y + 22.0
	else:
		at = _head + Vector2(-box.x / 2.0, -box.y - head_size - 10.0)
	var area := get_viewport_rect().size
	at.x = clampf(at.x, 8.0, area.x - box.x - 8.0)
	at.y = clampf(at.y, 8.0, area.y - box.y - 8.0)
	var r := Rect2(at, box)
	draw_rect(r.grow(outline), ink)
	draw_rect(r, Color("#2e221b"))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4.0)), c)
	var base := at + Vector2(label_pad.x, label_pad.y + label_font_size * 0.9)
	draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_font_size, 6, ink)
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_font_size, c.lightened(0.2) if mood != Mood.AIM else color_aim)
