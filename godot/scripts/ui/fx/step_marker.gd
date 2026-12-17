class_name StepMarker
extends Control
## The gold arrow over the table (Ante) or rival (Championship bracket) you face next. After a win it
## hops from the beaten one to the next. Drawn in code on the 3 px grid.

const G := 3.0

@export var color := Color("#f0c56a")
@export var edge := Color("#100d0d")
## Seconds and height (px) of the hop to the next table.
@export var move_time := 0.5
@export var hop := 60.0
## Idle bob: height in px, seconds per bob.
@export var bob := 6.0
@export var period := 1.1

var _t := 0.0
var _at := Vector2.ZERO
var _tw: Tween


func _ready() -> void:
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())


## Stand over `to`; with `from`, hop there from it after `wait` seconds, then call `landed`.
func point(to: Control, from: Control = null, wait := 0.0, landed := Callable()) -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	show()
	_at = _over(to)
	if from == null:
		return
	var a := _over(from)
	var b := _at
	_at = a
	_tw = create_tween()
	_tw.tween_interval(wait)
	_tw.tween_method(func(k: float) -> void:
		_at = a.lerp(b, k) - Vector2(0, sin(k * PI) * hop), 0.0, 1.0, move_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if landed.is_valid():
		_tw.tween_callback(landed)


func _over(c: Control) -> Vector2:
	var r := c.get_global_rect()
	return Vector2(r.get_center().x, r.position.y) - Vector2(size.x / 2.0, size.y - 9.0)


func _process(delta: float) -> void:
	_t += delta
	global_position = (_at - Vector2(0, absf(sin(_t * PI / period)) * bob)).snapped(Vector2.ONE * G)


## A pixel arrow pointing down: 13 x 12 grid pixels, with a dark outline.
func _draw() -> void:
	var rows := [5, 5, 5, 5, 13, 11, 9, 7, 5, 3, 1]
	for pass_i in 2:
		for i in rows.size():
			var r := Rect2((13 - rows[i]) / 2.0 * G, i * G, rows[i] * G, G)
			draw_rect(r.grow(G) if pass_i == 0 else r, edge if pass_i == 0 else (color.lightened(0.35) if i in [0, 4] else color))
