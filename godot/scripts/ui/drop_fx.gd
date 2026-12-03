class_name DropFx
extends Control
## The "it landed" feedback of a dropped card: a bright frame that snaps out of the landing spot
## and fades, a flash fill, and square pixel sparks thrown outward. A node in duel_ui.tscn
## (%DropFx); DuelUI calls burst(). Several bursts can run at once.

@export_group("Ring")
## Seconds a ring lives.
@export_range(0.1, 1.5, 0.05) var ring_time := 0.4
## How far the ring grows past the landing rect, px.
@export var ring_grow := 46.0
@export var ring_width := 8.0
## Alpha of the flash fill over the landing rect at the start.
@export_range(0.0, 1.0, 0.05) var flash := 0.55
@export_group("Sparks")
## Sparks at strength 1 (a recipe step); more for bigger moments.
@export var sparks := 22
@export var spark_speed := 520.0
@export var spark_size := 12.0
@export var spark_gravity := 1400.0
@export_range(0.1, 1.5, 0.05) var spark_time := 0.5
@export var ink := Color("#1a120d")

var _rings: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Burst around `rect` in `color`. strength 1 = a normal drop, 2+ = a finished dish.
func burst(rect: Rect2, color: Color, strength := 1.0) -> void:
	_rings.append({rect = rect, color = color, t = 0.0, grow = ring_grow * strength})
	if strength >= 1.5:
		_rings.append({rect = rect, color = Color.WHITE, t = -0.08, grow = ring_grow * strength * 1.4})
	var n := roundi(sparks * strength)
	var c := rect.get_center()
	for i in n:
		var a := TAU * (float(i) + randf() * 0.6) / n
		# Thrown from the rect's edge, mostly up and out.
		var dir := Vector2.from_angle(a)
		var start := c + Vector2(dir.x * rect.size.x * 0.5, dir.y * rect.size.y * 0.5)
		var v := dir * spark_speed * randf_range(0.6, 1.2) * sqrt(strength) + Vector2(0, -spark_speed * 0.35)
		_sparks.append({p = start, v = v, t = 0.0, life = spark_time * randf_range(0.7, 1.2),
				color = color.lightened(randf() * 0.4) if randf() < 0.7 else Color.WHITE,
				size = spark_size * randf_range(0.6, 1.2) * (1.0 + 0.25 * (strength - 1.0))})
	queue_redraw()


func busy() -> bool:
	return not _rings.is_empty() or not _sparks.is_empty()


func _process(delta: float) -> void:
	if not busy():
		return
	for r in _rings:
		r.t += delta
	_rings = _rings.filter(func(r: Dictionary) -> bool: return r.t < ring_time)
	for s in _sparks:
		s.t += delta
		s.v.y += spark_gravity * delta
		s.v *= 0.97
		s.p += s.v * delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s.t < s.life)
	queue_redraw()


func _draw() -> void:
	for r in _rings:
		if r.t < 0.0:
			continue
		var u: float = r.t / ring_time
		var e := 1.0 - pow(1.0 - u, 3.0)
		var rect: Rect2 = (r.rect as Rect2).grow(r.grow * e)
		var a := 1.0 - u
		if u < 0.35:
			draw_rect(r.rect, Color(r.color, flash * (1.0 - u / 0.35)))
		draw_rect(rect, Color(ink, a), false, ring_width + 6.0)
		draw_rect(rect, Color(r.color, a), false, ring_width)
	for s in _sparks:
		var a: float = 1.0 - s.t / s.life
		var sz: float = s.size * (0.5 + 0.5 * a)
		var p: Vector2 = s.p - Vector2.ONE * sz / 2.0
		draw_rect(Rect2(p - Vector2(2, 2), Vector2.ONE * (sz + 4.0)), Color(ink, a))
		draw_rect(Rect2(p, Vector2.ONE * sz), Color(s.color, a))
