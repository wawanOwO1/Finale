class_name CounterMarks
extends Control
## Layout D Counter overlay (UI_REDESIGN mockup): a gold bracket over each dish on the Counter with
## a "Name +Mult" tag, and a Link circle under every card two dishes share. Drawn over %Counter
## (same rect); duel_ui.gd fills `dishes` / `links` and pulses `glow` during the Serve count-up.

@export var card_top := 52.0
@export var card_height := 164.0
@export var bracket_y := 42.0
@export var tag_height := 26.0
@export var font_size := 17
@export var link_radius := 12.0

const GOLD := Color("#f2b632")
const INK := Color("#1c1310")
const RED := Color("#c83b2e")
const CREAM := Color("#f6ead2")

## Each: {x0, x1, name, mult}
var dishes: Array = []
## Card centers (local x) of the Link cards.
var links: PackedFloat32Array = []
## dish index -> 0..1 flash; "link<i>" -> 0..1
var glow := {}


func set_marks(d: Array, l: PackedFloat32Array) -> void:
	dishes = d
	links = l
	glow.clear()
	queue_redraw()


## (value first: Tween.tween_method passes it before the bound key)
func flash(amount: float, key: Variant) -> void:
	glow[key] = amount
	queue_redraw()


## Center of dish `i`'s tag (local).
func tag_center(i: int) -> Vector2:
	var dd: Dictionary = dishes[i]
	return Vector2((dd.x0 + dd.x1) / 2.0, bracket_y - tag_height / 2.0 - 4.0)


func link_center(i: int) -> Vector2:
	return Vector2(links[i], card_top + card_height + link_radius + 2.0)


func _draw() -> void:
	var font := get_theme_default_font()
	for i in dishes.size():
		var dd: Dictionary = dishes[i]
		var g: float = glow.get(i, 0.0)
		var col := GOLD.lerp(Color.WHITE, g * 0.6)
		var x0: float = dd.x0 + 4.0
		var x1: float = dd.x1 - 4.0
		var w := 3.0 + g * 2.0
		draw_line(Vector2(x0, bracket_y), Vector2(x1, bracket_y), col, w)
		draw_line(Vector2(x0, bracket_y - w / 2.0), Vector2(x0, card_top - 2.0), col, w)
		draw_line(Vector2(x1, bracket_y - w / 2.0), Vector2(x1, card_top - 2.0), col, w)
		# Tag: "Name +Mult" on a gold pill centered on the bracket.
		var name: String = dd.name
		var mult := " +%d" % dd.mult
		var nw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var mw := font.get_string_size(mult, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var max_w := maxf(40.0, x1 - x0 - 8.0)
		var tw := minf(nw + mw + 16.0, max_w)
		var c := tag_center(i)
		var r := Rect2(c.x - tw / 2.0, c.y - tag_height / 2.0, tw, tag_height)
		if g > 0.0:
			draw_rect(r.grow(3.0 + 4.0 * g), Color(GOLD, 0.35 * g))
		draw_rect(r, col)
		draw_rect(r, INK, false, 2.0)
		var base_y := c.y + font_size * 0.36
		var name_w := tw - mw - 16.0
		draw_string(font, Vector2(r.position.x + 8.0, base_y), name, HORIZONTAL_ALIGNMENT_LEFT, maxf(0.0, name_w), font_size, INK,
				TextServer.JUSTIFICATION_NONE)
		draw_string(font, Vector2(r.end.x - 8.0 - mw, base_y), mult, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, RED)
	for i in links.size():
		var g: float = glow.get("link%d" % i, 0.0)
		var p := link_center(i)
		var rad := link_radius * (1.0 + 0.4 * g)
		draw_circle(p, rad, GOLD.lerp(Color.WHITE, g * 0.6))
		draw_arc(p, rad, 0.0, TAU, 24, INK, 2.0)
		# two chain rings
		draw_arc(p + Vector2(-3.5, 0), 4.5, 0.0, TAU, 12, INK, 2.0)
		draw_arc(p + Vector2(3.5, 0), 4.5, 0.0, TAU, 12, INK, 2.0)
