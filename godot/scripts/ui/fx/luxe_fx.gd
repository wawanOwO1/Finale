class_name LuxeFx
extends Control
## The luxe "you got something" backdrop from the canvas pages (art/canvas/lib/fx.js: flowLight + partyBurst):
## slow gold rays and glow from `center`, two confetti poppers in the bottom corners that fire when the
## screen opens, confetti drifting down from the top and blinking twinkles. Drawn on the 640x360 grid
## (one grid pixel = `grid` px) so it stays pixel art. Sits under the screen's UI (Level up, End screen).

## Grid pixel size on the 1920x1080 Stage.
@export var grid := 3.0
## Where the rays start, in grid pixels.
@export var center := Vector2(320, 196)
## Ray reach and the bright glow radius (grid pixels).
@export var ray_length := 300.0
@export var glow_radius := 150.0
## Ray turn speed (radians per second).
@export var spin := 0.04
## Confetti per popper when the screen opens, and confetti falling from the top per second afterwards.
@export var burst := 120
@export var fall_rate := 14.0
## Twinkle positions (grid pixels; z = size).
@export var twinkles: Array[Vector3] = [Vector3(90, 110, 3), Vector3(246, 108, 4), Vector3(392, 110, 3),
		Vector3(544, 276, 3), Vector3(230, 278, 2), Vector3(176, 40, 3), Vector3(462, 40, 3), Vector3(40, 150, 2),
		Vector3(600, 180, 3)]
@export var show_poppers := true

const GOLD := Color("#d9a23e")
const GOLD_HI := Color("#f0c56a")
const CREAM := Color("#f0e2c8")
const CONF := [[Color("#d9a23e"), Color("#f0c56a")], [Color("#a24c43"), Color("#d9675c")],
		[Color("#4c716c"), Color("#5f8a84")], [Color("#76598a"), Color("#8f72a3")],
		[Color("#f0e2c8"), Color("#fff4dc")], [Color("#73875a"), Color("#93a879")]]

var _bits: Array[Dictionary] = []
var _t := 0.0
var _fall_acc := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_changed.connect(_on_visibility)
	_on_visibility()


func _on_visibility() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree():
		play()


## Fire both poppers and scatter the first confetti over the top.
func play() -> void:
	_bits.clear()
	_t = 0.0
	_rng.seed = 51
	for side in [1, -1]:
		var origin := Vector2(18 if side > 0 else 622, 350)
		for i in burst:
			var ang := deg_to_rad(-90 + side * (18 + _rng.randf() * 50))
			var speed := 120.0 + pow(_rng.randf(), 0.7) * 400.0
			_spawn(origin, Vector2(cos(ang), sin(ang)) * speed, _rng.randf() * 0.25)
	for i in 50:
		_spawn(Vector2(_rng.randf() * 640, -_rng.randf() * 120), Vector2(0, 18 + _rng.randf() * 20), 0.0)
	queue_redraw()


func _spawn(p: Vector2, v: Vector2, delay: float) -> void:
	_bits.append({p = p, v = v, delay = delay, kind = _rng.randi() % 6, color = _rng.randi() % CONF.size(),
			phase = _rng.randf() * TAU})


func _process(delta: float) -> void:
	_t += delta
	_fall_acc += delta * fall_rate
	while _fall_acc >= 1.0:
		_fall_acc -= 1.0
		_spawn(Vector2(_rng.randf() * 640, -6), Vector2(0, 16 + _rng.randf() * 18), 0.0)
	var keep: Array[Dictionary] = []
	for b in _bits:
		if b.delay > 0.0:
			b.delay -= delta
			keep.append(b)
			continue
		var v: Vector2 = b.v
		# Popper shots slow down fast (air), then everything flutters down.
		v = v * pow(0.3, delta)
		v.y = minf(v.y + 60.0 * delta, 34.0)
		b.v = v
		b.p += (v + Vector2(sin(_t * 3.0 + b.phase) * 8.0, 0)) * delta
		if b.p.y < 372:
			keep.append(b)
	_bits = keep
	queue_redraw()


func _draw() -> void:
	var g := grid
	var c := center * g
	# Rays: alternating wedges of warm gold, fading out with distance.
	draw_set_transform(c, 0.0, Vector2(1.5, 1.0))
	var n := 24
	for i in range(0, n, 2):
		var a0 := _t * spin + TAU * i / n + 0.05
		var a1 := a0 + TAU / n
		var far := ray_length * g
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cos(a0), sin(a0)) * far, Vector2(cos(a1), sin(a1)) * far]),
				PackedColorArray([Color(GOLD, 0.34), Color(GOLD, 0.0), Color(GOLD, 0.0)]))
	# Glow: stepped rings (pixel banding instead of a smooth gradient).
	var steps := 10
	for k in steps:
		var r := glow_radius * g * (1.0 - float(k) / steps)
		draw_circle(Vector2.ZERO, r, Color(GOLD_HI, 0.07), true, -1.0, false)
	draw_set_transform(Vector2.ZERO)
	# Confetti.
	for b in _bits:
		if b.delay > 0.0:
			continue
		var p: Vector2 = (b.p as Vector2).round()
		_confetti(p, b.kind, b.color)
	# Twinkles blink in turn.
	for i in twinkles.size():
		var tw := twinkles[i]
		var on := 0.5 + 0.5 * sin(_t * 2.4 + i * 1.7)
		if on > 0.25:
			_twinkle(Vector2(tw.x, tw.y), int(round(tw.z * on + 0.4)))
	if show_poppers:
		_popper(Vector2(14, 358), 1)
		_popper(Vector2(626, 358), -1)


func _r(x: float, y: float, w: float, h: float, col: Color) -> void:
	draw_rect(Rect2(x * grid, y * grid, w * grid, h * grid), col)


func _confetti(p: Vector2, kind: int, ci: int) -> void:
	var col: Color = CONF[ci][0]
	var hi: Color = CONF[ci][1]
	var x := p.x
	var y := p.y
	match kind:
		0: _r(x, y, 5, 3, col); _r(x, y, 5, 1, hi)
		1: _r(x, y, 3, 5, col); _r(x, y, 1, 5, hi)
		2: _r(x, y, 1, 5, hi); _r(x + 1, y + 1, 1, 3, col)
		3: _r(x, y, 2, 2, col); _r(x + 2, y + 1, 2, 2, col); _r(x + 4, y, 2, 2, col); _r(x + 6, y + 1, 2, 2, hi)
		4: _r(x, y, 2, 2, col); _r(x + 1, y + 2, 2, 2, col); _r(x, y + 4, 2, 2, hi)
		_: _r(x, y, 3, 3, hi); _r(x + 1, y + 1, 1, 1, col)


func _twinkle(p: Vector2, s: int) -> void:
	if s <= 0:
		return
	_r(p.x - s, p.y, 2 * s + 1, 1, GOLD_HI)
	_r(p.x, p.y - s, 1, 2 * s + 1, GOLD_HI)
	if s > 2:
		_r(p.x - 1, p.y - 1, 3, 3, GOLD_HI)
	_r(p.x, p.y, 1, 1, CREAM)


## Striped cone pointing up and inward (dir 1 = left corner, -1 = right corner).
func _popper(p: Vector2, dir: int) -> void:
	for j in 34:
		var w := 3 + floori(j * 0.42)
		var px := p.x + dir * floorf(j * 0.7)
		var stripe := floori(j / 5.0) % 2 == 1
		var x0 := px - floorf(w / 2.0) if dir > 0 else px - ceilf(w / 2.0)
		_r(x0, p.y - j, w, 1, Color("#a24c43") if stripe else GOLD)
		_r(x0 if dir > 0 else x0 + w - 1, p.y - j, 1, 1, Color("#d9675c") if stripe else GOLD_HI)
