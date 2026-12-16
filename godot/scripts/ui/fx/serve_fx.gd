class_name ServeFx
extends Control
## The Serve attack (GDD §4.5, %ServeFx in duel_ui.tscn): light runs from the Counter cards into an
## energy ball, then the ball fires one bolt per card at the rival. duel_ui.gd decides when and how
## hard; this node only draws and says when a bolt lands. One Control draws everything on the 3 px
## grid: no nodes, textures or shaders are made during a Serve.

signal bolt_landed(index: int)

const CORE := Color("#fff4dc")
const GLOW := Color("#f0c56a")
const RIM := Color("#d9763e")
const BURNT := [Color("#c3a284"), Color("#8b705b"), Color("#54433a")]

## Stage pixels per drawn pixel.
@export var grid := 3.0
@export_group("Ball")
## Ball radius in grid pixels for a small and for a huge Serve.
@export var radius_min := 10.0
@export var radius_max := 24.0
## Damage that draws the biggest ball.
@export var radius_full_at := 200
## Motes of light each card sends while the ball charges.
@export_range(0, 8) var motes_per_card := 3
@export_group("Bolts")
@export_range(0.05, 0.8, 0.01) var bolt_time := 0.2
## How far a bolt's path bends away from the straight line (stage px).
@export var bolt_curve := 120.0
@export var bolt_radius := 7.0
@export var trail_steps := 5

## FX Quality Low: fewer motes and no bolt trails.
var low := false
## ×3 while the player holds to speed up (duel_ui.gd sets it).
var speed := 1.0
var ball_at := Vector2.ZERO
var _radius := 0.0
var _radius_to := 0.0
var _pop := 0.0
var _colors: Array = [CORE, GLOW, RIM]
var _motes: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## Drop everything at once (a new duel).
func clear() -> void:
	_motes.clear()
	_bolts.clear()
	_radius = 0.0
	_radius_to = 0.0
	speed = 1.0
	set_process(false)
	queue_redraw()


## Light from every point in `from` (global) gathers into a ball at `at` during `time` seconds.
func charge(from: Array[Vector2], at: Vector2, damage: int, time: float, burnt := false) -> void:
	clear()
	_colors = BURNT if burnt else [CORE, GLOW, RIM]
	ball_at = at - global_position
	_radius_to = radius_for(damage)
	for i in from.size():
		for k in (1 if low else motes_per_card):
			_motes.append({from = from[i] - global_position + Vector2(randf_range(-40, 40), randf_range(-50, 30)),
					t = -randf() * 0.45, time = time * 0.55, bend = randf_range(-90.0, 90.0)})
	set_process(true)


func radius_for(damage: int) -> float:
	return lerpf(radius_min, radius_max, sqrt(clampf(float(damage) / radius_full_at, 0.0, 1.0)))


## The ball fires bolt `index` at `to` (global); the ball shrinks to `left` (0..1) of `damage`'s size.
func fire(index: int, to: Vector2, color: Color, icon: Texture2D, damage: int, left: float) -> void:
	_bolts.append({index = index, from = ball_at, to = to - global_position, t = 0.0, color = color, icon = icon,
			bend = bolt_curve * (-1.0 if index % 2 else 1.0)})
	_radius_to = radius_for(damage) * sqrt(clampf(left, 0.0, 1.0))
	_pop = 1.0
	set_process(true)


## One bolt from anywhere (the rival's Serve), no ball.
func shoot(from: Vector2, to: Vector2, color: Color) -> void:
	_bolts.append({index = -1, from = from - global_position, to = to - global_position, t = 0.0, color = color, icon = null, bend = 0.0})
	set_process(true)


## The ball bursts (the Signature cutscene takes over).
func release() -> void:
	_radius_to = 0.0
	_pop = 1.0


func busy() -> bool:
	return not _bolts.is_empty() or _radius > 0.5


func _process(delta: float) -> void:
	var dt := delta * speed
	_t += dt
	_pop = maxf(0.0, _pop - dt * 7.0)
	for m in _motes:
		m.t += dt / m.time
	var arrived := _motes.filter(func(m: Dictionary) -> bool: return m.t >= 1.0).size()
	if arrived > 0:
		_pop = maxf(_pop, 0.45)
		_motes = _motes.filter(func(m: Dictionary) -> bool: return m.t < 1.0)
	_radius = lerpf(_radius, _radius_to, 1.0 - exp(-dt * 9.0))
	if _radius_to == 0.0 and _radius < 0.6:
		_radius = 0.0
	var landed: Array[int] = []
	for b in _bolts:
		b.t += dt / bolt_time
		if b.t >= 1.0:
			landed.append(b.index)
	if not landed.is_empty():
		_bolts = _bolts.filter(func(b: Dictionary) -> bool: return b.t < 1.0)
	queue_redraw()
	if _bolts.is_empty() and _motes.is_empty() and _radius == 0.0 and _radius_to == 0.0:
		set_process(false)
	for i in landed:
		bolt_landed.emit(i)


func _path(from: Vector2, to: Vector2, bend: float, t: float) -> Vector2:
	var side := (to - from).orthogonal().normalized() * bend
	return from.lerp(to, t) + side * sin(t * PI)


func _blob(at: Vector2, r: float, c: Color) -> void:
	var g := at / grid
	PxDraw.ellipse(self, roundf(g.x), roundf(g.y), r, r, c, grid)


func _draw() -> void:
	for m in _motes:
		if m.t <= 0.0:
			continue
		var e: float = m.t * m.t
		_blob(_path(m.from, ball_at, m.bend, e), lerpf(3.5, 1.5, e), _colors[1])
		_blob(_path(m.from, ball_at, m.bend, e), lerpf(2.0, 1.0, e), _colors[0])
	if _radius > 0.5:
		var r := _radius * (1.0 + 0.05 * sin(_t * 22.0) + 0.16 * _pop)
		_blob(ball_at, r * 1.45, Color(_colors[2], 0.28))
		_blob(ball_at, r * 1.12, _colors[2])
		_blob(ball_at, r, _colors[1])
		_blob(ball_at + Vector2(-r * 0.12, -r * 0.16) * grid, r * 0.62, _colors[0])
		# Sparks circling the ball.
		for i in (3 if low else 6):
			var a := _t * 5.0 + i * TAU / (3 if low else 6)
			_blob(ball_at + Vector2(cos(a), sin(a) * 0.8) * r * 1.45 * grid, 1.5, _colors[0])
	for b in _bolts:
		# Starts slow, ends fast: it reads as a throw, not a slide.
		var e: float = b.t * b.t * 0.6 + b.t * 0.4
		if not low:
			for k in range(trail_steps, 0, -1):
				var tt := maxf(0.0, e - k * 0.06)
				_blob(_path(b.from, b.to, b.bend, tt), bolt_radius * (1.0 - k / (trail_steps + 1.5)), Color(b.color, 0.65))
		var p := _path(b.from, b.to, b.bend, e)
		_blob(p, bolt_radius * 1.25, b.color)
		_blob(p, bolt_radius, CORE)
		if b.icon:
			var s := Vector2.ONE * bolt_radius * 2.0 * grid
			draw_texture_rect(b.icon, Rect2(((p - s / 2.0) / grid).round() * grid, s), false)
