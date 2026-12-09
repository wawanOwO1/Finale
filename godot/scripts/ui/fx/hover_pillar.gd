class_name HoverPillar
extends Control
## Card picker hover (art/canvas/README.md motion notes; town_screens.html pillarGlow + hoverGlow):
## a gold light pillar from the top of the screen to the bottom behind the hovered card, motes drifting
## up inside it, and a gold halo around the card. Follows the hovered card, fades in ~0.12 s and out
## ~0.15 s. Sits behind the cards (TownView calls show_for / fade).

## Grid pixel size on the 1920x1080 Stage.
@export var grid := 3.0
## Soft bloom past each side of the card (grid pixels) and the halo reach around the card.
@export var bloom := 40.0
@export var halo := 18.0
@export var fade_in := 0.12
@export var fade_out := 0.15
## Rising motes inside the pillar.
@export var motes := 70

const GOLD := Color("#f0c56a")
const CREAM := Color("#fff1d0")

var strength := 0.0
var _target: Control
var _rect := Rect2()
var _tween: Tween
var _t := 0.0
var _seeds: PackedFloat32Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in motes * 3:
		_seeds.append(rng.randf())
	set_process(false)


## Light up behind `card` (any Control; its global rect is followed while it moves).
func show_for(card: Control) -> void:
	var first := _target == null or strength < 0.05
	_target = card
	if first:
		_rect = _card_rect()
	_fade_to(1.0, fade_in)
	set_process(true)


func fade(card: Control = null) -> void:
	if card != null and card != _target:
		return
	_fade_to(0.0, fade_out)


func _fade_to(v: float, t: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "strength", v, t)
	if v == 0.0:
		_tween.tween_callback(func() -> void:
			_target = null
			set_process(false)
			queue_redraw())


func _card_rect() -> Rect2:
	if _target == null or not is_instance_valid(_target):
		return _rect
	var inv := get_global_transform().affine_inverse()
	var r := _target.get_global_rect()
	return Rect2(inv * r.position, r.size / get_global_transform().get_scale())


func _process(delta: float) -> void:
	_t += delta
	var want := _card_rect()
	_rect.position = _rect.position.lerp(want.position, minf(1.0, delta * 18.0))
	_rect.size = want.size
	queue_redraw()


func _draw() -> void:
	if strength <= 0.0 or _rect.size.x <= 0.0:
		return
	var g := grid
	var x0 := snappedf(_rect.position.x, g)
	var w := snappedf(_rect.size.x, g)
	var cy := _rect.get_center().y
	var h := size.y
	var mid := x0 + w / 2.0
	var b := bloom * g
	# The pillar, one grid column at a time: flat inside the card's width, a soft bloom at the sides,
	# brightest at the card's height, faint streaks and a white-hot core.
	var x := x0 - b
	while x < x0 + w + b:
		var dx := maxf(maxf(x0 - x, 0.0), x - (x0 + w - g))
		var ah := pow(maxf(0.0, 1.0 - dx / b), 2.2) if dx > 0.0 else 1.0
		var streak := 0.08 if dx == 0.0 and int((x - x0) / g) % 19 < 2 else 0.0
		var a := minf(0.62, (0.4 + streak) * ah) * strength
		var core := pow(maxf(0.0, 1.0 - absf(x + g / 2.0 - mid) / (w * 0.3)), 1.5) * 0.32 * strength
		var top := Color(GOLD, a * 0.55).blend(Color(CREAM, core * 0.55))
		var at := Color(GOLD, a).blend(Color(CREAM, core))
		_column(x, g, 0.0, cy, h, top, at)
		x += g
	# Halo around the card: stepped rings, strongest at the edge.
	var card := Rect2(x0, snappedf(_rect.position.y, g), w, snappedf(_rect.size.y, g))
	for i in range(int(halo), 0, -1):
		var d := i * g
		var al := pow(maxf(0.0, 1.0 - float(i) / 20.0), 1.6) * 0.85 * strength * 0.35
		draw_rect(card.grow(d), Color(GOLD, al), false, g)
	# Rising motes.
	for i in motes:
		var sx := _seeds[i * 3]
		var speed := 20.0 + _seeds[i * 3 + 1] * 40.0
		var mx := snappedf(x0 - 10 * g + sx * (w + 20 * g), g)
		var my := snappedf(fposmod(_seeds[i * 3 + 2] * h - _t * speed * g / 3.0, h), g)
		var col := CREAM if i % 2 == 0 else GOLD
		col.a = strength * (0.5 + 0.5 * sin(_t * 3.0 + i))
		draw_rect(Rect2(mx, my, g, g), col)
		if i % 9 == 0:
			draw_rect(Rect2(mx - g, my, 3 * g, g), Color(GOLD, col.a * 0.7))
			draw_rect(Rect2(mx, my - g, g, 3 * g), Color(GOLD, col.a * 0.7))


## One column of the pillar: faded at the top and bottom, full at the card's height (cy).
func _column(x: float, cw: float, y0: float, cy: float, y1: float, edge: Color, peak: Color) -> void:
	var pts := PackedVector2Array([Vector2(x, y0), Vector2(x + cw, y0), Vector2(x + cw, cy), Vector2(x, cy)])
	draw_polygon(pts, PackedColorArray([edge, edge, peak, peak]))
	pts = PackedVector2Array([Vector2(x, cy), Vector2(x + cw, cy), Vector2(x + cw, y1), Vector2(x, y1)])
	draw_polygon(pts, PackedColorArray([peak, peak, edge, edge]))
