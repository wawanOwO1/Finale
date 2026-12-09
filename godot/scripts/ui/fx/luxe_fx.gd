class_name LuxeFx
extends Control
## The luxe "you got something" backdrop from the canvas pages (art/canvas/lib/fx.js flowLight +
## partyBurst; duel_moments.html 4), animated for as long as the screen is shown (Vampire Survivors chest
## style): the Light child (luxe_light.gdshader) turns the gold rays and breathes the glow; confetti
## drifts slowly down from the top like snow and tumbles, twinkles blink in turn.
## Drawn on the 640x360 grid (one grid pixel = `grid` px) so it stays pixel art. Sits under the
## screen's UI (Chef's Flow pick, Victory, Level up, End screen). Stops and frees its confetti when hidden.
## scenes/ui/fx/luxe_fx.tscn.

## FX Quality Low (FxDirector sets it): half the confetti.
static var low_quality := false

## Grid pixel size on the 1920x1080 Stage.
@export var grid := 3.0
@export_group("Light")
## Where the rays start, in grid pixels.
@export var center := Vector2(320, 196):
	set(v):
		center = v
		_push_light()
## Ray reach and the bright glow radius (grid pixels).
@export var ray_length := 300.0:
	set(v):
		ray_length = v
		_push_light()
@export var glow_radius := 150.0:
	set(v):
		glow_radius = v
		_push_light()
## Ray turn speed (radians per second).
@export var spin := 0.12:
	set(v):
		spin = v
		_push_light()
## Ray strength (1 = as on the canvas page) and glow strength at the center.
@export var ray_alpha := 1.0:
	set(v):
		ray_alpha = v
		_push_light()
@export var glow_alpha := 0.55:
	set(v):
		glow_alpha = v
		_push_light()
## Glow breathing: share of the glow and speed (radians per second).
@export var pulse := 0.18:
	set(v):
		pulse = v
		_push_light()
@export var pulse_speed := 2.2:
	set(v):
		pulse_speed = v
		_push_light()
## Dark dim under the light (0 = none; the Flow pick uses 0.8 over the table).
@export_range(0.0, 1.0, 0.05) var dim := 0.0:
	set(v):
		dim = v
		_push_light()
## Extra glows (grid px): xy = center, z = radius, w = strength. At most 3 (behind the pick cards).
@export var halos: Array[Vector4] = []:
	set(v):
		halos = v
		_push_light()
@export_group("Confetti")
## Confetti already spread over the screen when it opens (so it is snowing from the first frame).
@export var start_count := 220
## Confetti entering at the top per second, and the most confetti alive at once.
@export var fall_rate := 12.0
@export var max_bits := 400
## Fall speed range (grid pixels per second) and side-to-side sway (grid pixels per second).
@export var fall_speed := Vector2(10, 22)
@export var sway := 6.0
## Tumble speed (radians per second): strips flip between flat, edge-on and upright.
@export var tumble := 4.0
@export_group("Twinkles")
## Twinkle positions (grid pixels; z = size).
@export var twinkles: Array[Vector3] = [Vector3(90, 110, 3), Vector3(246, 108, 4), Vector3(392, 110, 3),
		Vector3(544, 276, 3), Vector3(230, 278, 2), Vector3(176, 40, 3), Vector3(462, 40, 3), Vector3(40, 150, 2),
		Vector3(600, 180, 3)]
## Blink speed (radians per second).
@export var twinkle_speed := 2.4

const GOLD := Color("#d9a23e")
const GOLD_HI := Color("#f0c56a")
const CREAM := Color("#f0e2c8")
const CONF := [[Color("#d9a23e"), Color("#f0c56a")], [Color("#a24c43"), Color("#d9675c")],
		[Color("#4c716c"), Color("#5f8a84")], [Color("#76598a"), Color("#8f72a3")],
		[Color("#f0e2c8"), Color("#fff4dc")], [Color("#73875a"), Color("#93a879")]]

@onready var _light: ColorRect = $Light

var _bits: Array[Dictionary] = []
var _t := 0.0
var _fall_acc := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_push_light()
	resized.connect(_push_light)
	visibility_changed.connect(_on_visibility)
	_on_visibility()


func _on_visibility() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree():
		play()
	else:
		_bits.clear()


## Start the snowfall: confetti already spread over the whole screen.
func play() -> void:
	_bits.clear()
	_t = 0.0
	_rng.seed = 51
	for i in _scaled(start_count):
		_spawn(Vector2(_rng.randf() * 640, -6 + _rng.randf() * 372))
	queue_redraw()


## Number of particles for the current quality.
func _scaled(n: float) -> int:
	return int(n * (0.5 if low_quality else 1.0))


func _spawn(p: Vector2) -> void:
	if _bits.size() >= _scaled(max_bits):
		return
	_bits.append({p = p, v = lerpf(fall_speed.x, fall_speed.y, _rng.randf()), kind = _rng.randi() % 6, color = _rng.randi() % CONF.size(),
			phase = _rng.randf() * TAU})


func _push_light() -> void:
	if not is_node_ready():
		return
	var m := _light.material as ShaderMaterial
	if m == null:
		return
	m.set_shader_parameter("cells", size / grid)
	m.set_shader_parameter("center", center)
	m.set_shader_parameter("ray_length", ray_length)
	m.set_shader_parameter("glow_radius", glow_radius)
	m.set_shader_parameter("spin", spin)
	m.set_shader_parameter("ray_alpha", ray_alpha)
	m.set_shader_parameter("glow_alpha", glow_alpha)
	m.set_shader_parameter("pulse", pulse)
	m.set_shader_parameter("pulse_speed", pulse_speed)
	m.set_shader_parameter("dim", dim)
	m.set_shader_parameter("halo_count", mini(3, halos.size()))
	for i in 3:
		m.set_shader_parameter("halo%d" % i, halos[i] if i < halos.size() else Vector4.ZERO)


func _process(delta: float) -> void:
	_t += delta
	_fall_acc += delta * fall_rate * (0.5 if low_quality else 1.0)
	while _fall_acc >= 1.0:
		_fall_acc -= 1.0
		_spawn(Vector2(_rng.randf() * 640, -6))
	var keep: Array[Dictionary] = []
	for b in _bits:
		# Drift down slowly, swaying side to side.
		b.p += Vector2(sin(_t * 1.6 + b.phase) * sway, b.v) * delta
		if b.p.y < 372:
			keep.append(b)
	_bits = keep
	queue_redraw()


func _draw() -> void:
	# Confetti (whole grid pixels).
	for b in _bits:
		var p: Vector2 = (b.p as Vector2).round()
		_confetti(p, _tumbled(b), b.color)
	# Twinkles blink in turn.
	for i in twinkles.size():
		var tw := twinkles[i]
		var on := 0.5 + 0.5 * sin(_t * twinkle_speed + i * 1.7)
		if on > 0.25:
			_twinkle(Vector2(tw.x, tw.y), int(round(tw.z * on + 0.4)))


## The shape a piece shows this frame: strips flip flat → edge-on → upright as they tumble.
func _tumbled(b: Dictionary) -> int:
	var kind: int = b.kind
	if kind > 1:
		return kind
	var f := sin(_t * tumble + b.phase)
	if absf(f) < 0.35:
		return 2
	return 0 if f > 0.0 else 1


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

