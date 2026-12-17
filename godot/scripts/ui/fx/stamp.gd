class_name Stamp
extends Control
## A crooked ink stamp in the middle of its own rect (WON on a beaten table, SOLD on a bought item).
## slam() drops it in; without it the stamp is simply there.

@export var text := "WON"
@export var color := Color("#f0c56a")
@export var font_size := 45
@export var tilt_degrees := -10.0
## Dark plate behind the letters, so the stamp reads on any picture.
@export var plate := Color("#1d1817e0")
@export var slam_time := 0.16


static func make(words: String, ink: Color, px := 45) -> Stamp:
	var s := Stamp.new()
	s.text = words
	s.color = ink
	s.font_size = px
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	return s


## Hidden for `wait` seconds, then slams down from 2.4x.
func slam(wait := 0.0) -> void:
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(maxf(wait, 0.02))
	tw.tween_callback(func() -> void:
		pivot_offset = size / 2.0
		scale = Vector2.ONE * 2.4)
	tw.tween_property(self, "scale", Vector2.ONE, slam_time).from(Vector2.ONE * 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "modulate:a", 1.0, slam_time * 0.6)
	tw.tween_callback(_thud)


func _thud() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_event("hit", {intensity = 0.25, volume_db = -8.0})


func _draw() -> void:
	draw_on(self, size / 2.0, text, color, plate, font_size, deg_to_rad(tilt_degrees))
	draw_set_transform(Vector2.ZERO)


## The stamp itself, also used by MenuBoard, which draws its tickets in one canvas item.
static func draw_on(c: Control, at: Vector2, words: String, ink: Color, back: Color, px: int, tilt: float, zoom := 1.0) -> void:
	var font := c.get_theme_default_font()
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var line := maxf(3.0, px / 7.5)
	var box := Rect2(-Vector2(w, px) / 2.0, Vector2(w, px)).grow_individual(px * 0.4, px * 0.35, px * 0.4, px * 0.35)
	c.draw_set_transform(at, tilt, Vector2.ONE * zoom)
	c.draw_rect(box, back)
	c.draw_rect(box.grow(-line / 2.0), ink, false, line)
	var base := (font.get_ascent(px) - font.get_descent(px)) / 2.0
	c.draw_string(font, Vector2(-w / 2.0, base), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
